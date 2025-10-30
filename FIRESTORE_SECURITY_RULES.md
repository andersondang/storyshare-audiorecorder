# Firestore Security Rules Documentation

## Overview
This document explains the Firestore Security Rules implemented for the StoryShare authentication system.

## Collections Secured

### 1. `users` Collection
**Purpose**: Stores complete user profiles with username and phone number lookups

**Security Rules**:
- ✅ **Read/Write**: Only by the authenticated user who owns the document
- ✅ **Collection Queries**: Allowed for authenticated users (enables username/phone lookups)
- ✅ **Validation**: Enforces required fields and data types
- ✅ **Username Format**: 3-30 characters, alphanumeric + underscore only
- ✅ **Phone Format**: Valid international format (E.164)

**Data Structure**:
```json
{
  "uid": "firebase_user_id",
  "username": "john_doe",
  "phoneNumber": "+1234567890",
  "createdAt": "2024-01-01T00:00:00Z",
  "lastLoginAt": "2024-01-02T12:00:00Z"
}
```

**Document ID**: Firebase Auth UID

## Authentication Methods Supported

### 1. Username + Password Login
- Query users collection by username field
- Convert username to email format for Firebase Auth
- Sign in with email/password

### 2. Phone + Password Login  
- Query users collection by phone number field
- Extract username from user profile
- Convert username to email format for Firebase Auth
- Sign in with email/password

### 3. Phone + SMS Login
- Direct phone number verification via Firebase Auth
- Create/link user profile after verification

## Security Features

### ✅ Authentication Required
- All operations require a valid Firebase Authentication token
- Anonymous users cannot access any data

### ✅ User Isolation
- Users can only access their own profile data
- No cross-user data access permitted

### ✅ Data Validation
- **Username**: 3-30 chars, alphanumeric + underscore only
- **Phone**: Valid E.164 international format
- **UID**: Must match authenticated user's ID

### ✅ Controlled Lookup Access
- Username availability checking requires authentication
- Phone number lookups require authentication
- Prevents enumeration attacks
- Users can only create/modify their own profiles

### ✅ Fail-Safe Default
- All undefined paths deny access
- No accidental data exposure

## Database Design Benefits

### Single Collection Advantages
- **Simplified Structure**: No need to maintain duplicate data across collections
- **Atomic Operations**: User profile creation/deletion is a single operation
- **Efficient Queries**: Indexed queries by username and phone number
- **Reduced Complexity**: Fewer collections to manage and secure

### Query Performance
- Firestore automatically indexes username and phone number fields
- Compound indexes can be created for complex queries if needed
- Collection-level queries enabled for lookup operations

## Deployment Instructions

### Prerequisites
- Firebase project with Firestore enabled
- Firebase Authentication configured
- Phone authentication enabled (for SMS login)

### Manual Deployment
Since Firebase CLI may not be installed, deploy rules manually:

1. Go to [Firebase Console](https://console.firebase.google.com)
2. Select your StoryShare project
3. Navigate to Firestore Database → Rules tab
4. Copy the rules from `firestore.rules` file
5. Paste into the console editor
6. Click "Publish"

### Required Indexes
The following composite indexes may need to be created based on query patterns:

- Single field indexes: `username`, `phoneNumber` (auto-created)
- Composite indexes: Create as needed based on app usage

### Migration from Dual-Collection Structure
If migrating from the previous `users` + `usernames` structure:

1. **Data Migration**: Copy all data from `usernames` collection into corresponding `users` documents
2. **Deploy New Rules**: Update security rules to remove `usernames` collection
3. **Update Client Code**: Deploy updated service methods
4. **Cleanup**: Delete `usernames` collection after successful migration

## Monitoring and Maintenance

### Performance Monitoring
- Monitor query performance in Firebase Console
- Add indexes for slow queries as identified
- Review security rule logs for denied requests

### Security Auditing
- Regular review of authentication patterns
- Monitor for unusual access patterns
- Validate that user isolation is maintained

## Troubleshooting

### Common Issues
1. **Permission Denied**: Ensure user is authenticated and accessing own data
2. **Username Conflicts**: Check username availability before creation
3. **Query Limits**: Be aware of Firestore query limitations and costs

### Query Examples
```javascript
// Check username availability
db.collection('users')
  .where('username', '==', username.toLowerCase())
  .limit(1)
  .get()

// Find user by phone number  
db.collection('users')
  .where('phoneNumber', '==', phoneNumber)
  .limit(1)
  .get()
```