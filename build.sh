#!/bin/bash

# Generate version based on date + time
VERSION=$(date +"%Y%m%d-%H%M")

# Update index.html with the new version
sed -i '' "s/flutter_bootstrap.js\?v=[0-9a-zA-Z.-]*/flutter_bootstrap.js?v=$VERSION/g" build/web/index.html

echo "✅ Version updated to: $VERSION"