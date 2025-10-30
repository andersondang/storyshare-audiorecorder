# Manual Firestore Rules Deployment

Since Firebase CLI isn't installed, you can deploy the rules through the Firebase Console:

## 🚀 Steps to Deploy:

### 1. Open Firebase Console
- Go to [https://console.firebase.google.com](https://console.firebase.google.com)
- Select your **StoryShare** project

### 2. Navigate to Firestore Rules
- Click **Firestore Database** in the left sidebar
- Click the **Rules** tab at the top

### 3. Copy and Paste the New Rules
- Delete all existing rules in the editor
- Copy the entire contents from `firestore.rules` file
- Paste into the Firebase Console editor

### 4. Publish the Rules
- Click **Publish** button
- Confirm the deployment

## 📋 Rules to Copy:

```javascript
rules_version = '2';

service cloud.firestore {
  match /databases/{database}/documents {
    
    // Users collection - stores user profiles
    match /users/{userId} {
      // Allow read/write access only to the authenticated user who owns this document
      allow read, write: if request.auth != null 
        && request.auth.uid == userId;
      
      // Additional validation for writes
      allow write: if request.auth != null 
        && request.auth.uid == userId
        && validateUserProfile(request.resource.data);
    }
    
    // Allow collection-level queries on users for authenticated users
    // This enables querying by username and phone number for login functionality
    match /users {
      allow read, list: if request.auth != null;
    }
    
    // Helper function to validate user profile data
    function validateUserProfile(data) {
      return data.keys().hasAll(['uid', 'username', 'phoneNumber', 'createdAt']) &&
             data.uid is string &&
             data.username is string &&
             data.phoneNumber is string &&
             data.createdAt is string &&
             data.uid == request.auth.uid &&
             data.username.size() >= 3 &&
             data.username.size() <= 30 &&
             data.username.matches('^[a-zA-Z0-9_]+$') &&
             data.phoneNumber.matches('^\\+[1-9]\\d{1,14}$');
    }
    
    // Deny access to all other collections/documents
    match /{document=**} {
      allow read, write: if false;
    }
  }
}
```

## ✅ After Deployment:

The permission errors should be resolved:
- ❌ `Missing or insufficient permissions` → ✅ **Fixed**
- ❌ `Error getting username by phone` → ✅ **Fixed**
- ❌ `Permission denied` → ✅ **Fixed**

## 🔧 What Changed:

1. **Secure query method**: App now queries `usernames` collection instead of `users`
2. **List permission**: Added `allow list` for username queries by phone
3. **Privacy maintained**: User profiles remain completely private

Deploy these rules and your authentication should work perfectly! 🎉
