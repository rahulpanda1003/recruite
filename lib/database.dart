import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:mongo_dart/mongo_dart.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Db? _db;
  // NOTE: Replace with your MongoDB server IP. The default port is 27017.
  // static const String _dbUrl = 'mongodb://10.0.0.2:27017/recruite';
  static String get _dbUrl {
    // Use 10.0.2.2 for Android Emulator to access host machine localhost.
    // Use 127.0.0.1 for Windows/Linux/macOS or iOS Simulator.
    if (Platform.isAndroid) return 'mongodb://10.0.2.2:27017/recruite';
    return 'mongodb://127.0.0.1:27017/recruite';
  }

  // Collections
  DbCollection? get users => _db?.collection('users');
  DbCollection? get companies => _db?.collection('companies');
  DbCollection? get jobs => _db?.collection('jobs');
  DbCollection? get applications => _db?.collection('applications');

  Future<void> connect() async {
    if (_db != null && _db!.isConnected) {
      print("Already connected to MongoDB.");
      return;
    }
    try {
      _db = await Db.create(_dbUrl);
      await _db!.open();
      print('Connected to MongoDB');
    } catch (e) {
      print('Error connecting to MongoDB: $e');
      rethrow;
    }
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
      print('MongoDB connection closed');
    }
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    final digest = sha256.convert(bytes);
    return digest.toString();
  }

  // --- AUTH FUNCTIONS ---

  Future<Map<String, dynamic>?> signUp({
    required String name,
    required String password,
    required String identifier, // phone for user, email for company
    required String userType, // 'user' or 'company'
  }) async {
    final hashedPassword = _hashPassword(password);
    final collection = userType == 'user' ? users : companies;
    final key = userType == 'user' ? 'phone' : 'email';

    final existing = await collection?.findOne({key: identifier});
    if (existing != null) {
      throw 'An account with this $key already exists.';
    }

    var result;
    if (userType == 'user') {
      result = await collection?.insertOne({
        'name': name,
        'phone': identifier,
        'password': hashedPassword,
        'education': [],
        'projects': [],
        'experience': [],
        'rewards': [],
        'patents': [],
        'research_papers': [],
        'skills': [],
      });
    } else {
      result = await collection?.insertOne({
        'name': name,
        'email': identifier,
        'password': hashedPassword,
        'jobs': [],
      });
    }

    if (result?.isSuccess ?? false) {
      final doc = await collection?.findOne({key: identifier});
      return doc;
    }
    return null;
  }

  Future<Map<String, dynamic>?> login({
    required String identifier, // phone for user, email for company
    required String password,
    required String userType, // 'user' or 'company'
  }) async {
    final hashedPassword = _hashPassword(password);
    final collection = userType == 'user' ? users : companies;
    final key = userType == 'user' ? 'phone' : 'email';

    final account = await collection?.findOne(
      where.eq(key, identifier).eq('password', hashedPassword),
    );

    return account;
  }

  Future<void> reloadUser(ObjectId userId, Function(Map<String, dynamic>) onReload) async {
    final user = await users?.findOne(where.id(userId));
    if (user != null) onReload(user);
  }

  // --- USER PROFILE FUNCTIONS ---

  Future<bool> updateUserProfile(ObjectId userId, Map<String, dynamic> data) async {
    final result = await users?.updateOne(where.id(userId), {r'$set': data});
    return result?.isSuccess ?? false;
  }

  Future<bool> addUserArrayItem(ObjectId userId, String arrayName, Map<String, dynamic> item) async {
    final result = await users?.updateOne(where.id(userId), modify.push(arrayName, item));
    return result?.isSuccess ?? false;
  }

  // --- COMPANY/JOB FUNCTIONS ---

  Future<ObjectId?> postJob(ObjectId companyId, Map<String, dynamic> jobData) async {
    jobData['companyId'] = companyId;
    jobData['postedAt'] = DateTime.now();
    jobData['status'] = 'active'; // Default status
    final result = await jobs?.insertOne(jobData);
    return result?.id;
  }

  Future<List<Map<String, dynamic>>> getJobs() async {
    // Only show active jobs to users
    final jobList = await jobs?.find(where.eq('status', 'active').sortBy('postedAt', descending: true)).toList();
    return jobList ?? [];
  }

  Future<List<Map<String, dynamic>>> getCompanyJobs(ObjectId companyId) async {
    final jobList = await jobs?.find(where.eq('companyId', companyId).sortBy('postedAt', descending: true)).toList();
    return jobList ?? [];
  }

  Future<bool> updateJobStatus(ObjectId jobId, String status) async {
    final result = await jobs?.updateOne(where.id(jobId), modify.set('status', status));
    return result?.isSuccess ?? false;
  }

  // --- APPLICATION FUNCTIONS ---

  Future<bool> applyForJob(ObjectId userId, ObjectId jobId) async {
    // Check if already applied
    final existing = await applications?.findOne(where.eq('userId', userId).eq('jobId', jobId));
    if (existing != null) {
      throw 'You have already applied for this job.';
    }

    final result = await applications?.insertOne({
      'userId': userId,
      'jobId': jobId,
      'status': 'applied', // e.g., applied, viewed, accepted, rejected
      'appliedAt': DateTime.now(),
    });
    return result?.isSuccess ?? false;
  }

  Future<List<Map<String, dynamic>>> getApplicationsForUser(ObjectId userId) async {
    final pipeline = [
      {
        r'$match': {'userId': userId}
      },
      {
        r'$lookup': {
          'from': 'jobs',
          'localField': 'jobId',
          'foreignField': '_id',
          'as': 'job'
        }
      },
      {r'$unwind': {'path': r'$job', 'preserveNullAndEmptyArrays': true}},
      {
        r'$lookup': {
          'from': 'companies',
          'localField': 'job.companyId',
          'foreignField': '_id',
          'as': 'company'
        }
      },
      {r'$unwind': {'path': r'$company', 'preserveNullAndEmptyArrays': true}},
      {r'$sort': {'appliedAt': -1}}
    ];
    return await applications?.aggregateToStream(pipeline).toList() ?? [];
  }

  Future<List<Map<String, dynamic>>> getJobApplicants(ObjectId jobId) async {
    final pipeline = [
      {
        r'$match': {'jobId': jobId}
      },
      {
        r'$lookup': {
          'from': 'users',
          'localField': 'userId',
          'foreignField': '_id',
          'as': 'user'
        }
      },
      {r'$unwind': r'$user'},
      {r'$sort': {'appliedAt': -1}}
    ];
    return await applications?.aggregateToStream(pipeline).toList() ?? [];
  }

  Future<bool> updateApplicationStatus(ObjectId appId, String status) async {
    final result = await applications?.updateOne(where.id(appId), modify.set('status', status));
    return result?.isSuccess ?? false;
  }
}