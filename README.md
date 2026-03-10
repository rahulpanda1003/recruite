# Recruite

Recruite is a modern Flutter-based recruitment application designed to bridge the gap between job seekers and companies. It features a clean, role-based interface backed by a MongoDB database, allowing users to build comprehensive profiles and companies to manage job postings and applications efficiently.

## Features

### General
*   **Dual Role Authentication:** Secure Login and Sign Up functionality for both Users (Job Seekers) and Companies.
*   **MongoDB Integration:** Robust backend database connection with platform-specific handling (Android Emulator vs. Localhost).

### For Users (Job Seekers)
*   **Interactive Dashboard:** Easy navigation between Jobs, Application History, and Profile.
*   **Profile Management:**
    *   Editable sections for Education, Projects, Experience, Rewards, and Skills.
    *   Dynamic addition of multiple entries for each section.
*   **Job Discovery:** Browse a list of active job openings with details like package and required skills.
*   **Smart Application System:**
    *   Apply for jobs directly from the listing.
    *   **Profile Validation:** Enforces mandatory fields (Education and Skills) before allowing applications.
*   **Application Tracking:** View history of applied jobs and track real-time status (Applied, Accepted, Rejected).

### For Companies (Recruiters)
*   **Job Management:**
    *   Post new job opportunities with detailed descriptions, packages, and requirements.
    *   Toggle job status (Active/Inactive) to control visibility.
*   **Applicant Tracking System:**
    *   View a list of applicants for each posted job.
    *   **Detailed Applicant Review:** Access full applicant profiles including Education, Skills, and Experience.
    *   **Status Control:** Accept or Reject applications with immediate status updates for the user.
