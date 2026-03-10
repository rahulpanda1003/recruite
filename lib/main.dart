import 'package:flutter/material.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'database.dart';

/*
  NOTE: As per the request, all screens and models are in this single `main.dart` file.
  In a real-world application, it is highly recommended to split this code into multiple
  files and directories for better organization and maintainability.
  For example:
  - /lib
    - /models
      - user_model.dart
      - company_model.dart
    - /providers
      - auth_provider.dart
    - /screens
      - /auth
        - login_screen.dart
        - signup_screen.dart
      - /user
        - user_dashboard.dart
      - /company
        - company_dashboard.dart
    - /services
      - database.dart
    - /widgets
      - custom_textfield.dart
    - main.dart
*/

void main() async {
  // Ensure Flutter is initialized.
  WidgetsFlutterBinding.ensureInitialized();
  // Connect to the database before running the app.
  try {
    await DatabaseService().connect();
  } catch (e) {
    print("Database connection error: $e");
  }
  runApp(const MyApp());
}

// --- AUTHENTICATION PROVIDER ---

enum UserType { user, company, none }

class AuthProvider with ChangeNotifier {
  Map<String, dynamic>? _currentUser;
  UserType _userType = UserType.none;

  Map<String, dynamic>? get currentUser => _currentUser;
  UserType get userType => _userType;
  bool get isLoggedIn => _currentUser != null;

  final DatabaseService _dbService = DatabaseService();

  Future<void> login(String identifier, String password, UserType type) async {
    final user = await _dbService.login(
      identifier: identifier,
      password: password,
      userType: type == UserType.user ? 'user' : 'company',
    );
    if (user != null) {
      _currentUser = user;
      _userType = type;
      notifyListeners();
    } else {
      throw 'Login failed. Please check your credentials.';
    }
  }

  Future<void> signUp({
    required String name,
    required String password,
    required String identifier,
    required UserType type,
  }) async {
    final user = await _dbService.signUp(
      name: name,
      password: password,
      identifier: identifier,
      userType: type == UserType.user ? 'user' : 'company',
    );
    if (user != null) {
      _currentUser = user;
      _userType = type;
      notifyListeners();
    } else {
      throw 'Signup failed.';
    }
  }

  void logout() {
    _currentUser = null;
    _userType = UserType.none;
    notifyListeners();
  }

  Future<void> reloadUser() async {
    if (_currentUser != null && _currentUser!['_id'] != null) {
      await _dbService.reloadUser(
          _currentUser!['_id'], (updated) => _currentUser = updated);
      notifyListeners();
    }
  }
}

// --- ROOT WIDGET ---

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AuthProvider(),
      child: MaterialApp(
        title: 'Recruite',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: Colors.blueGrey,
            brightness: Brightness.dark,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xFF121212),
          cardTheme: CardThemeData(
            elevation: 2,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          inputDecorationTheme: InputDecorationTheme(
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        home: const AuthWrapper(),
      ),
    );
  }
}

// --- SCREEN WRAPPER ---

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    if (authProvider.isLoggedIn) {
      if (authProvider.userType == UserType.user) {
        return const UserDashboard();
      } else if (authProvider.userType == UserType.company) {
        return const CompanyDashboard();
      }
    }
    return const LoginScreen();
  }
}

// --- AUTH SCREENS ---

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  UserType _userType = UserType.user;
  bool _isLoading = false;

  void _login() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        await Provider.of<AuthProvider>(context, listen: false).login(
          _identifierController.text,
          _passwordController.text,
          _userType,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Welcome Back', style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 8),
                Text('Login to your account', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 40),
                SegmentedButton<UserType>(
                  segments: const [
                    ButtonSegment(value: UserType.user, label: Text('User'), icon: Icon(Icons.person)),
                    ButtonSegment(value: UserType.company, label: Text('Company'), icon: Icon(Icons.business)),
                  ],
                  selected: {_userType},
                  onSelectionChanged: (newSelection) {
                    setState(() {
                      _userType = newSelection.first;
                    });
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _identifierController,
                  decoration: InputDecoration(
                    labelText: _userType == UserType.user ? 'Phone Number' : 'Company Email',
                    prefixIcon: Icon(_userType == UserType.user ? Icons.phone : Icons.email),
                  ),
                  validator: (value) => value!.isEmpty ? 'Please enter your credentials' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                  ),
                  obscureText: true,
                  validator: (value) => value!.isEmpty ? 'Please enter your password' : null,
                ),
                const SizedBox(height: 30),
                _isLoading
                    ? const CircularProgressIndicator()
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _login,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text('Login'),
                        ),
                      ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (_) {
                      return const SignUpScreen();
                    }));
                  },
                  child: const Text("Don't have an account? Sign Up"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  UserType _userType = UserType.user;
  bool _isLoading = false;

  void _signUp() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      try {
        await Provider.of<AuthProvider>(context, listen: false).signUp(
          name: _nameController.text,
          identifier: _identifierController.text,
          password: _passwordController.text,
          type: _userType,
        );
        if (mounted) {
          Navigator.pop(context);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(e.toString())));
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SegmentedButton<UserType>(
                  segments: const [
                    ButtonSegment(
                        value: UserType.user,
                        label: Text('User'),
                        icon: Icon(Icons.person)),
                    ButtonSegment(
                        value: UserType.company,
                        label: Text('Company'),
                        icon: Icon(Icons.business)),
                  ],
                  selected: {_userType},
                  onSelectionChanged: (newSelection) {
                    setState(() {
                      _userType = newSelection.first;
                    });
                  },
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.badge),
                  ),
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _identifierController,
                  decoration: InputDecoration(
                    labelText: _userType == UserType.user
                        ? 'Phone Number'
                        : 'Company Email',
                    prefixIcon: Icon(_userType == UserType.user
                        ? Icons.phone
                        : Icons.email),
                  ),
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your credentials' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  decoration: const InputDecoration(
                    labelText: 'Password',
                    prefixIcon: Icon(Icons.lock),
                  ),
                  obscureText: true,
                  validator: (value) =>
                      value!.isEmpty ? 'Please enter your password' : null,
                ),
                const SizedBox(height: 30),
                _isLoading
                    ? const CircularProgressIndicator()
                    : SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _signUp,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                          child: const Text('Sign Up'),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- USER DASHBOARD ---

class UserDashboard extends StatefulWidget {
  const UserDashboard({super.key});

  @override
  State<UserDashboard> createState() => _UserDashboardState();
}

class _UserDashboardState extends State<UserDashboard> {
  int _selectedIndex = 0;

  static const List<Widget> _widgetOptions = <Widget>[
    UserJobListScreen(),
    UserApplicationsScreen(),
    UserProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext acontext) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('User Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              Provider.of<AuthProvider>(context, listen: false).logout();
            },
          ),
        ],
      ),
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(12.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: NavigationBar(
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.work_outline),
                selectedIcon: Icon(Icons.work),
                label: 'Jobs',
              ),
              NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'Applications',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onItemTapped,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          ),
        ),
      ),
    );
  }
}

// --- USER PROFILE SCREEN ---

class UserProfileScreen extends StatefulWidget {
  const UserProfileScreen({super.key});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  // In a real app, you'd fetch this data and handle state updates properly.
  // Here we use the data from the AuthProvider and reload it after updates.

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.currentUser;

    if (user == null) {
      return const Center(child: Text('User not found.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        _buildProfileHeader(context, user),
        const SizedBox(height: 24),
        _buildSection(
          context: context,
          title: 'Education',
          items: (user['education'] as List?) ?? [],
          itemBuilder: (item) => ListTile(
            title: Text(item['institution'] ?? 'N/A'),
            subtitle: Text("${item['degree']} • ${item['start']} - ${item['end']}"),
          ),
          onAdd: () => _showAddDialog(context, 'education'),
        ),
        _buildSection(
          context: context,
          title: 'Projects',
          items: (user['projects'] as List?) ?? [],
          itemBuilder: (item) => ListTile(
            title: Text(item['name'] ?? 'N/A'),
            subtitle: Text(item['description'] ?? ''),
          ),
          onAdd: () => _showAddDialog(context, 'projects'),
        ),
        _buildSection(
          context: context,
          title: 'Experience',
          items: (user['experience'] as List?) ?? [],
          itemBuilder: (item) => ListTile(
            title: Text(item['role'] ?? 'N/A'),
            subtitle: Text(item['company_name'] ?? 'N/A'),
          ),
          onAdd: () => _showAddDialog(context, 'experience'),
        ),
        _buildSection(
          context: context,
          title: 'Rewards',
          items: (user['rewards'] as List?) ?? [],
          itemBuilder: (item) => ListTile(title: Text(item['name'] ?? 'N/A')),
          onAdd: () => _showAddDialog(context, 'rewards'),
        ),
        _buildSection(
          context: context,
          title: 'Skills',
          items: (user['skills'] as List?) ?? [],
          itemBuilder: (item) => ListTile(title: Text(item['name'] ?? 'N/A')),
          onAdd: () => _showAddDialog(context, 'skills'),
        ),
      ],
    );
  }

  Widget _buildProfileHeader(BuildContext context, Map<String, dynamic> user) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 40,
              child: Icon(Icons.person, size: 40),
            ),
            const SizedBox(height: 16),
            Text(user['name'] ?? 'User Name', style: Theme.of(context).textTheme.headlineSmall),
            Text(user['phone'] ?? 'Phone Number', style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }

  // Generic Dialog for adding items
  void _showAddDialog(BuildContext context, String type) {
    final formKey = GlobalKey<FormState>();
    final Map<String, String> values = {};

    // Define fields based on type
    List<String> fields = [];
    if (type == 'education') {
      fields = ['degree', 'institution', 'start', 'end'];
    } else if (type == 'projects') {
      fields = ['name', 'description', 'links'];
    } else if (type == 'experience') {
      fields = ['role', 'company_name', 'start', 'end', 'description'];
    } else if (type == 'skills') {
      fields = ['name'];
    } else {
      fields = ['name', 'description', 'datetime'];
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add ${type[0].toUpperCase()}${type.substring(1)}'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: fields.map((field) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12.0),
                  child: TextFormField(
                    decoration: InputDecoration(
                        labelText: field.replaceAll('_', ' ').toUpperCase()),
                    onSaved: (val) => values[field] = val ?? '',
                    validator: (val) =>
                        val!.isEmpty ? 'Field required' : null,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState!.validate()) {
                formKey.currentState!.save();
                final auth = Provider.of<AuthProvider>(context, listen: false);
                final userId = auth.currentUser!['_id'];
                
                await DatabaseService().addUserArrayItem(userId, type, values);
                await auth.reloadUser(); // Refresh UI
                if (mounted) Navigator.pop(ctx);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required BuildContext context,
    required String title,
    required List items,
    required Widget Function(dynamic item) itemBuilder,
    required VoidCallback onAdd,
  }) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: onAdd,
                  tooltip: 'Add $title',
                ),
              ],
            ),
            const Divider(),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16.0),
                child: Center(child: Text('No items added yet.')),
              )
            else
              ...items.map((item) => itemBuilder(item)),
          ],
        ),
      ),
    );
  }
}

// --- COMPANY DASHBOARD ---

class CompanyDashboard extends StatefulWidget {
  const CompanyDashboard({super.key});

  @override
  State<CompanyDashboard> createState() => _CompanyDashboardState();
}

class _CompanyDashboardState extends State<CompanyDashboard> {
  int _selectedIndex = 0;

  static const List<Widget> _widgetOptions = <Widget>[
    CompanyJobsScreen(),
    CompanyProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final companyName = authProvider.currentUser?['name'] ?? 'Company';

    return Scaffold(
      appBar: AppBar(
        title: Text('$companyName Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () {
              authProvider.logout();
            },
          ),
        ],
      ),
      body: Center(
        child: _widgetOptions.elementAt(_selectedIndex),
      ),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (_) {
                  return const PostJobScreen();
                }));
              },
              label: const Text('Post Job'),
              icon: const Icon(Icons.add),
            )
          : null,
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(12.0),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: NavigationBar(
            destinations: const <Widget>[
              NavigationDestination(
                icon: Icon(Icons.business_center_outlined),
                selectedIcon: Icon(Icons.business_center),
                label: 'Jobs',
              ),
              NavigationDestination(
                icon: Icon(Icons.apartment_outlined),
                selectedIcon: Icon(Icons.apartment),
                label: 'Profile',
              ),
            ],
            selectedIndex: _selectedIndex,
            onDestinationSelected: _onItemTapped,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          ),
        ),
      ),
    );
  }
}

// --- NEW SCREENS START HERE ---

class UserJobListScreen extends StatefulWidget {
  const UserJobListScreen({super.key});

  @override
  State<UserJobListScreen> createState() => _UserJobListScreenState();
}

class _UserJobListScreenState extends State<UserJobListScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _allJobs = [];
  List<Map<String, dynamic>> _filteredJobs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchJobs();
    _searchController.addListener(_filterJobs);
  }

  @override
  void dispose() {
    _searchController.removeListener(_filterJobs);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchJobs() async {
    try {
      final jobs = await DatabaseService().getJobs();
      if (mounted) {
        setState(() {
          _allJobs = jobs;
          _filteredJobs = jobs;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to load jobs: $e')));
      }
    }
  }

  void _filterJobs() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredJobs = _allJobs.where((job) {
        final role = (job['role'] as String?)?.toLowerCase() ?? '';
        final skills = (job['skills'] as String?)?.toLowerCase() ?? '';
        return role.contains(query) || skills.contains(query);
      }).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              labelText: 'Filter by role or skills',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            ),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _filteredJobs.isEmpty
                  ? const Center(child: Text('No active jobs found.'))
                  : Consumer<AuthProvider>(
                      builder: (context, auth, child) {
                        final user = auth.currentUser;
                        final isProfileComplete = user != null &&
                            (user['education'] as List? ?? []).isNotEmpty &&
                            (user['skills'] as List? ?? []).isNotEmpty;

                        return ListView.builder(
                          itemCount: _filteredJobs.length,
                          padding: const EdgeInsets.all(12),
                          itemBuilder: (context, index) {
                            final job = _filteredJobs[index];
                            return Card(
                              child: ListTile(
                                title: Text(job['role'] ?? 'Role',
                                    style: const TextStyle(fontWeight: FontWeight.bold)),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                        "Package: ${job['package'] ?? 'N/A'} | Skills: ${job['skills'] ?? ''}"),
                                    const SizedBox(height: 4),
                                    Text(job['description'] ?? ''),
                                  ],
                                ),
                                isThreeLine: true,
                                trailing: ElevatedButton(
                                  onPressed: isProfileComplete
                                      ? () => _applyForJob(context, auth, job['_id'])
                                      : () => _showIncompleteProfileWarning(context),
                                  child: const Text('Apply'),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
        ),
      ],
    );
  }

  void _applyForJob(BuildContext context, AuthProvider auth, ObjectId jobId) async {
    try {
      await DatabaseService().applyForJob(auth.currentUser!['_id'], jobId);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Applied successfully!')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  void _showIncompleteProfileWarning(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please add Education and Skills to your profile to apply.'),
        duration: Duration(seconds: 3),
      ),
    );
  }
}

class UserApplicationsScreen extends StatelessWidget {
  const UserApplicationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getApplicationsForUser(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final apps = snapshot.data ?? [];

        if (apps.isEmpty) return const Center(child: Text('You haven\'t applied to any jobs yet.'));

        return ListView.builder(
          itemCount: apps.length,
          padding: const EdgeInsets.all(12),
          itemBuilder: (context, index) {
            final app = apps[index];
            final job = app['job'] ?? {};
            final company = app['company'] ?? {};
            final status = app['status'] ?? 'unknown';
            
            Color statusColor = Colors.grey;
            if (status == 'accepted') statusColor = Colors.green;
            if (status == 'rejected') statusColor = Colors.red;
            if (status == 'applied') statusColor = Colors.blue;

            return Card(
              child: ListTile(
                title: Text(job['role'] ?? 'Unknown Role'),
                subtitle: Text("${company['name'] ?? 'Company'} • Applied: ${DateFormat.yMMMd().format(app['appliedAt'] ?? DateTime.now())}"),
                trailing: Chip(
                  label: Text(status.toUpperCase()),
                  backgroundColor: statusColor.withOpacity(0.2),
                  labelStyle: TextStyle(color: statusColor),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class CompanyJobsScreen extends StatefulWidget {
  const CompanyJobsScreen({super.key});

  @override
  State<CompanyJobsScreen> createState() => _CompanyJobsScreenState();
}

class _CompanyJobsScreenState extends State<CompanyJobsScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context, listen: false);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: DatabaseService().getCompanyJobs(auth.currentUser!['_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        final jobs = snapshot.data ?? [];

        if (jobs.isEmpty) return const Center(child: Text('No jobs posted yet.'));

        return ListView.builder(
          itemCount: jobs.length,
          padding: const EdgeInsets.all(12),
          itemBuilder: (context, index) {
            final job = jobs[index];
            final isActive = job['status'] == 'active';

            return Card(
              child: Column(
                children: [
                  ListTile(
                    title: Text(job['role'] ?? 'Role'),
                    subtitle: Text("Posted: ${DateFormat.yMMMd().format(job['postedAt'] ?? DateTime.now())}\nApplicants: Tap to view"),
                    trailing: Switch(
                      value: isActive,
                      onChanged: (val) async {
                        await DatabaseService().updateJobStatus(job['_id'], val ? 'active' : 'inactive');
                        setState(() {});
                      },
                    ),
                    onTap: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => JobApplicantsScreen(jobId: job['_id'], jobTitle: job['role'])));
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class PostJobScreen extends StatefulWidget {
  const PostJobScreen({super.key});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, dynamic> _formData = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Post New Job')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _buildField('role', 'Job Role'),
              _buildField('description', 'Description', maxLines: 3),
              _buildField('skills', 'Skills (comma separated)'),
              _buildField('package', 'Package (e.g. 10 LPA)'),
              _buildField('duration', 'Duration (per day)'),
              _buildField('working_days', 'Working Days (per week)'),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    if (_formKey.currentState!.validate()) {
                      _formKey.currentState!.save();
                      final auth = Provider.of<AuthProvider>(context, listen: false);
                      await DatabaseService().postJob(auth.currentUser!['_id'], _formData);
                      if (mounted) Navigator.pop(context);
                    }
                  },
                  child: const Text('Post Job'),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildField(String key, String label, {int maxLines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: TextFormField(
        decoration: InputDecoration(labelText: label),
        maxLines: maxLines,
        validator: (v) => v!.isEmpty ? 'Required' : null,
        onSaved: (v) => _formData[key] = v,
      ),
    );
  }
}

class JobApplicantsScreen extends StatefulWidget {
  final ObjectId jobId;
  final String? jobTitle;
  const JobApplicantsScreen({super.key, required this.jobId, this.jobTitle});

  @override
  State<JobApplicantsScreen> createState() => _JobApplicantsScreenState();
}

class _JobApplicantsScreenState extends State<JobApplicantsScreen> {
  List<Map<String, dynamic>> _allApplicants = [];
  List<Map<String, dynamic>> _filteredApplicants = [];
  String _selectedStatus = 'all';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchApplicants();
  }

  Future<void> _fetchApplicants() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final applicants = await DatabaseService().getJobApplicants(widget.jobId);
      if (mounted) {
        setState(() {
          _allApplicants = applicants;
          _filterApplicants(); // Apply initial/current filter
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load applicants: $e')));
      }
    }
  }

  void _filterApplicants([String? status]) {
    if (status != null) {
      _selectedStatus = status;
    }

    setState(() {
      if (_selectedStatus == 'all') {
        _filteredApplicants = _allApplicants;
      } else {
        _filteredApplicants = _allApplicants.where((app) {
          return app['status'] == _selectedStatus;
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Applicants for ${widget.jobTitle}')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
            child: Wrap(
              spacing: 8.0,
              children: ['all', 'applied', 'accepted', 'rejected'].map((status) {
                return FilterChip(
                  label: Text(status.toUpperCase()),
                  selected: _selectedStatus == status,
                  onSelected: (selected) {
                    if (selected) _filterApplicants(status);
                  },
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredApplicants.isEmpty
                    ? const Center(child: Text('No applicants match the filter.'))
                    : ListView.builder(
                        itemCount: _filteredApplicants.length,
                        itemBuilder: (context, index) {
                          final app = _filteredApplicants[index];
                          final user = app['user'];
                          final status = app['status'];

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: ExpansionTile(
                              title: Text(user['name'] ?? 'Unknown User'),
                              subtitle: Text("Status: ${status.toUpperCase()}"),
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(16.0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text("Phone: ${user['phone'] ?? 'N/A'}"),
                                      _buildApplicantDetailSection(context, 'Education', user['education'] as List?),
                                      _buildApplicantDetailSection(context, 'Skills', user['skills'] as List?),
                                      _buildApplicantDetailSection(context, 'Experience', user['experience'] as List?),
                                      _buildApplicantDetailSection(context, 'Projects', user['projects'] as List?),
                                      const SizedBox(height: 16),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          TextButton(
                                            onPressed: () => _updateStatus(app['_id'], 'rejected'),
                                            child: const Text('Reject', style: TextStyle(color: Colors.red)),
                                          ),
                                          const SizedBox(width: 8),
                                          ElevatedButton(
                                            onPressed: () => _updateStatus(app['_id'], 'accepted'),
                                            child: const Text('Accept'),
                                          ),
                                        ],
                                      )
                                    ],
                                  ),
                                )
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildApplicantDetailSection(
      BuildContext context, String title, List<dynamic>? items) {
    if (items == null || items.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const Divider(),
          ...items.map((item) {
            if (title == 'Education') {
              return ListTile(
                dense: true,
                title: Text(item['institution'] ?? 'N/A'),
                subtitle: Text(
                    "${item['degree']} (${item['start']} - ${item['end']})"),
              );
            }
            if (title == 'Experience') {
              return ListTile(
                dense: true,
                title: Text(item['role'] ?? 'N/A'),
                subtitle: Text(item['company_name'] ?? 'N/A'),
              );
            }
            // For Skills, Projects, etc.
            return ListTile(dense: true, title: Text(item['name'] ?? 'N/A'));
          }).toList(),
        ],
      ),
    );
  }

  Future<void> _updateStatus(ObjectId appId, String status) async {
    await DatabaseService().updateApplicationStatus(appId, status);
    setState(() {}); // Refresh list
  }
}

class CompanyProfileScreen extends StatelessWidget {
  const CompanyProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<AuthProvider>(context).currentUser;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.business, size: 80),
          const SizedBox(height: 16),
          Text(user?['name'] ?? 'Company Name', style: Theme.of(context).textTheme.headlineMedium),
          Text(user?['email'] ?? 'Email', style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    );
  }
}
