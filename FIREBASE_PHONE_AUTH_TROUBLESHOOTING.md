# Firebase Phone Authentication Troubleshooting

## Common "Internal Error" Causes and Solutions

### 1. Phone Authentication Not Enabled in Firebase Console
**Symptom**: "An internal error has occurred" during SMS verification

**Solution**:
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: `storyshare-audiorecorder`
3. Go to **Authentication** > **Sign-in method**
4. Enable **Phone** authentication provider
5. Save changes

### 2. iOS APNs Configuration Missing
**Symptom**: Phone auth works in simulator but fails on physical iOS devices

**Solution**:
1. In Firebase Console, go to **Project Settings** > **Cloud Messaging**
2. Upload your **APNs Authentication Key** or **APNs Certificate**
3. For development: Use **APNs Development Certificate**
4. For production: Use **APNs Production Certificate**

### 3. Bundle ID Mismatch
**Symptom**: "app-not-authorized" or internal errors

**Solution**:
1. Verify `ios/Runner/Info.plist` Bundle ID matches Firebase project
2. Current Bundle ID: `com.storyshare.audiorecorder`
3. Check Firebase Console > Project Settings > iOS apps
4. Ensure Bundle ID matches exactly

### 4. GoogleService-Info.plist Issues
**Symptom**: Configuration errors or internal errors

**Solution**:
1. Download fresh `GoogleService-Info.plist` from Firebase Console
2. Replace `ios/Runner/GoogleService-Info.plist`
3. Ensure file is added to Xcode project (already done)
4. Clean and rebuild: `flutter clean && flutter pub get`

### 5. Network/Firewall Issues
**Symptom**: Network-related errors or timeouts

**Solution**:
1. Check internet connection
2. Test on different networks (cellular vs WiFi)
3. Verify Firebase services aren't blocked by firewall

### 6. Phone Number Format Issues
**Symptom**: "invalid-phone-number" errors

**Solution**:
1. Ensure phone numbers are in E.164 format: `+1XXXXXXXXXX`
2. Use only US phone numbers (current implementation)
3. Verify `USPhoneNumberUtils.getFullPhoneNumber()` output

## Debugging Steps

### 1. Check Firebase Initialization
Look for this log message:
```
Firebase initialized successfully
```

### 2. Check Phone Number Format
Look for this log message:
```
Sending verification code to: +1XXXXXXXXXX (Original input: XXXXXXXXXX)
```

### 3. Check Firebase Auth Status
Look for this log message:
```
Firebase Auth initialized: [DEFAULT], Current user: null
```

### 4. Monitor Detailed Error Logs
The app now logs detailed error information:
```
Phone verification failed: Code: internal-error, Message: ..., Details: ...
```

## Testing Phone Auth

### Test Phone Numbers (Development Only)
Firebase provides test phone numbers for development:
1. Go to Firebase Console > Authentication > Sign-in method > Phone
2. Add test phone numbers like `+1 650-555-3434` with code `123456`
3. These work without sending actual SMS

### Production Testing
1. Use real phone numbers
2. Ensure SMS delivery is working
3. Monitor Firebase Console > Authentication > Users for successful registrations

## Configuration Files to Check

### 1. `ios/Runner/GoogleService-Info.plist`
```xml
<key>GOOGLE_APP_ID</key>
<string>1:98276488370:ios:9eb29a44640804235505ab</string>
<key>BUNDLE_ID</key>
<string>com.storyshare.audiorecorder</string>
```

### 2. `lib/firebase_options.dart`
```dart
static const FirebaseOptions ios = FirebaseOptions(
  apiKey: 'AIzaSyCcWplSTuCSl4Q5dJNmeO-cBWnVaJsmQk4',
  appId: '1:98276488370:ios:9eb29a44640804235505ab',
  // ...
);
```

## Contact Information
If the issue persists after trying these solutions:
1. Check Firebase Console > Support
2. Review Firebase Auth documentation
3. Contact Firebase Support with:
   - Project ID: `storyshare-audiorecorder`
   - Error logs from app
   - Steps to reproduce
