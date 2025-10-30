# 🚨 URGENT: Deploy Storage Rules Manually

## **Current Error:**
```
[firebase_storage/unauthorized] User is not authorized to perform the desired action.
```

## **Root Cause:**
Firebase Storage security rules are **NOT deployed** yet. The fixed rules exist in your `storage.rules` file but need to be deployed to Firebase.

## 🚀 **Option 1: Try Automated Script (Recommended)**

```bash
# Run the deployment script
./scripts/deploy-storage-rules.sh
```

If this fails due to Node.js version issues, use Option 2.

## 🔧 **Option 2: Manual Deployment via Firebase Console**

### **Step 1: Copy Rules**
Copy the entire content from your local `storage.rules` file:

```javascript
rules_version = '2';

service firebase.storage {
  match /b/{bucket}/o {
    // Audio clips are user-isolated and require authentication
    match /audio_clips/{userId}/{allPaths=**} {
      // Allow read only if:
      // 1. User is authenticated
      // 2. User is accessing their own files (userId matches auth.uid)
      allow read: if request.auth != null 
                  && request.auth.uid == userId;
      
      // Allow write (upload) only if:
      // 1. User is authenticated
      // 2. User is accessing their own files (userId matches auth.uid)
      // 3. File is an audio file (.m4a extension)
      // 4. File size is within limit (50MB)
      allow write: if request.auth != null 
                   && request.auth.uid == userId
                   && isValidUpload();
      
      // Allow delete only if user owns the file
      allow delete: if request.auth != null 
                   && request.auth.uid == userId;
    }
    
    // Deny all other access
    match /{allPaths=**} {
      allow read, write: if false;
    }
  }
}

// Helper function to validate upload requirements
function isValidUpload() {
  return request.resource != null
         && request.resource.name.matches('.*\\.(m4a|mp3|wav|aac)$')
         && request.resource.size <= 50 * 1024 * 1024;
}
```

### **Step 2: Deploy via Console**
1. **Open**: https://console.firebase.google.com
2. **Select project**: `storyshare-audiorecorder`  
3. **Navigate**: Storage → Rules (left sidebar)
4. **Replace** all existing rules with the content from Step 1
5. **Click**: "Publish"
6. **Wait**: ~10 seconds for deployment

## 🎯 **What This Fixes:**

### **Before (Current Error):**
- ❌ `[firebase_storage/unauthorized]` error
- ❌ Audio uploads fail completely
- ❌ Recording workflow broken

### **After (Fixed):**
- ✅ Audio uploads work properly  
- ✅ User can only access their own files
- ✅ 50MB file size limit enforced
- ✅ Only audio files allowed (.m4a, .mp3, .wav, .aac)

## ⏰ **Critical Priority:**
**This must be deployed immediately** to fix the audio upload authorization errors. The Storage rules are the missing piece that prevents users from uploading recordings.

## 🔍 **Verification:**
After deployment, test by:
1. Recording a new audio clip in your app
2. Watch for successful upload (no more authorization errors)
3. Check Firebase Storage console for uploaded files

**Deploy the Storage rules now to fix the audio upload functionality!** 🎵
