#!/bin/sh
# `npm install -g npm` replaces the npm folder with another version. Unpacking
# over it would mix the two, so start clean. Other global tools are not touched.
set -e
rm -rf /usr/lib/node_modules/npm
