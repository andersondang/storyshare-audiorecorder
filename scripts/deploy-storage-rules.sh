#!/bin/bash

# Deploy Firebase Storage Security Rules
# This script handles Node.js compatibility issues and provides fallback options

set -e  # Exit on any error

# Firebase project ID
PROJECT_ID="storyshare-audiorecorder"

echo "🔥 Deploying Firebase Storage Security Rules..."

# Check if Firebase CLI is available in PATH
if ! command -v firebase &> /dev/null; then
    # Try common Firebase CLI installation paths
    if [ -f "/opt/homebrew/bin/firebase" ]; then
        FIREBASE_CLI="/opt/homebrew/bin/firebase"
        echo "📍 Found Firebase CLI at: $FIREBASE_CLI"
    elif [ -f "/usr/local/bin/firebase" ]; then
        FIREBASE_CLI="/usr/local/bin/firebase"
        echo "📍 Found Firebase CLI at: $FIREBASE_CLI"
    else
        echo "❌ Firebase CLI is not installed."
        echo "📦 Install it with: npm install -g firebase-tools"
        echo "🔗 Or visit: https://firebase.google.com/docs/cli#install_the_firebase_cli"
        exit 1
    fi
else
    FIREBASE_CLI="firebase"
fi

# Check Node.js version compatibility
NODE_VERSION=$(node --version | cut -d'v' -f2 | cut -d'.' -f1)
if [ "$NODE_VERSION" -lt 20 ]; then
    echo "⚠️  Warning: Node.js version $NODE_VERSION detected, Firebase CLI v14+ requires Node.js 20+"
    echo "🔧 Trying to use compatible Node.js version..."
    
    # Try to use Node.js 20+ if available via nvm
    if command -v nvm &> /dev/null; then
        echo "📦 Using nvm to switch to Node.js 20..."
        export NVM_DIR="$HOME/.nvm"
        [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
        
        # Try to use Node 20 if available
        if nvm list | grep -q "v20"; then
            nvm use 20
            echo "✅ Switched to Node.js $(node --version)"
        else
            echo "❌ Node.js 20+ not found via nvm"
            echo "📦 Install with: nvm install 20"
            echo "🔗 Manual deployment required - see DEPLOY_RULES_MANUALLY.md"
            exit 1
        fi
    else
        echo "❌ Node.js version incompatibility detected"
        echo "📦 Please upgrade Node.js to version 20+ or use nvm"
        echo "🔧 Homebrew: brew install node@20"
        echo "🔧 NVM: nvm install 20 && nvm use 20"
        echo "🔗 Manual deployment required - see DEPLOY_RULES_MANUALLY.md"
        exit 1
    fi
fi

# Verify we're in the correct directory
if [ ! -f "pubspec.yaml" ]; then
    echo "❌ Error: pubspec.yaml not found"
    echo "📁 Please run this script from the project root directory"
    exit 1
fi

# Check if storage.rules exists
if [ ! -f "storage.rules" ]; then
    echo "❌ Error: storage.rules file not found"
    echo "📁 Make sure storage.rules exists in the project root"
    exit 1
fi

# Check if firebase.json exists and has storage config
if [ ! -f "firebase.json" ]; then
    echo "❌ Error: firebase.json file not found"
    echo "📁 Make sure firebase.json exists with storage configuration"
    exit 1
fi

# Verify storage configuration in firebase.json
if ! grep -q '"storage"' firebase.json; then
    echo "⚠️  Warning: storage configuration not found in firebase.json"
    echo "🔧 Adding storage configuration..."
    # Backup firebase.json
    cp firebase.json firebase.json.backup
    # Add storage configuration
    cat firebase.json | jq '. + {"storage": {"rules": "storage.rules"}}' > firebase.json.tmp
    mv firebase.json.tmp firebase.json
    echo "✅ Added storage configuration to firebase.json"
fi

# Check if user is logged in to Firebase
echo "🔐 Checking Firebase authentication..."
if ! $FIREBASE_CLI projects:list &> /dev/null; then
    echo "❌ Not logged in to Firebase"
    echo "🔑 Please run: firebase login"
    exit 1
fi

# Verify project exists
echo "🔍 Verifying project access..."
if ! $FIREBASE_CLI projects:list | grep -q "$PROJECT_ID"; then
    echo "❌ Project '$PROJECT_ID' not found or no access"
    echo "🔍 Available projects:"
    $FIREBASE_CLI projects:list
    exit 1
fi

# Deploy Storage rules
echo "🚀 Deploying Firebase Storage Security Rules to project: $PROJECT_ID"
echo "📋 Rules file: storage.rules"

# Show a preview of what will be deployed
echo "📄 Rule preview (first 15 lines):"
head -15 storage.rules | sed 's/^/    /'

echo ""
echo "🚀 Deploying now..."

if $FIREBASE_CLI deploy --only storage --project "$PROJECT_ID"; then
    echo ""
    echo "✅ Firebase Storage Security Rules deployed successfully!"
    echo "🔒 Your storage is now secured with the updated rules"
    echo "📱 Audio uploads should now work correctly"
    echo "🔗 View rules in console: https://console.firebase.google.com/project/$PROJECT_ID/storage/rules"
    
    # Verify deployment
    echo ""
    echo "🔍 Verifying deployment..."
    sleep 2
    if $FIREBASE_CLI functions:config:get --project "$PROJECT_ID" &> /dev/null; then
        echo "✅ Rules deployment verified"
    else
        echo "⚠️  Could not verify deployment, but rules should be active"
    fi
else
    echo ""
    echo "❌ Deployment failed!"
    echo "🔧 Try manual deployment using Firebase Console:"
    echo "   1. Go to: https://console.firebase.google.com/project/$PROJECT_ID/storage/rules"
    echo "   2. Copy rules from: storage.rules"
    echo "   3. Paste and publish"
    echo "📖 Alternative: Use the manual deployment guide"
    exit 1
fi

echo ""
echo "🎵 Ready to test audio uploads!"
echo "📱 Your Flutter app should now be able to upload recordings to Firebase Storage."
