#!/bin/bash

set -e

if [[ -d "/workspace/frappe-bench/apps/frappe" ]]
then
    echo "Bench already exists, skipping init"
    exit 0
fi

rm -rf /workspaces/frappe_codespace/.git

source /home/frappe/.nvm/nvm.sh
nvm install 18
nvm alias default 18
nvm use 18

echo "nvm use 18" >> ~/.bashrc
echo "alias ll='ls -la'" >> ~/.bashrc
cd /workspace

#install missing libs
npm install -g yarn

#install specific frappe version

bench init \
--ignore-exist \
--skip-redis-config-generation \
--frappe-branch version-15 \
frappe-bench

cd frappe-bench

bench setup requirements

# Use containers instead of localhost
bench set-mariadb-host mariadb
bench set-redis-cache-host redis-cache:6379
bench set-redis-queue-host redis-queue:6379
bench set-redis-socketio-host redis-socketio:6379

# check in common_site_config.json that:
 #"redis_cache": "redis://redis-cache:6379",
 #"redis_queue": "redis://redis-queue:6379",
 #"redis_socketio": "redis://redis-socketio:6379",
 #"db_host": "mariadb",


# Remove redis from Procfile
sed -i '/redis/d' ./Procfile

bench new-site dev.localhost \
--mariadb-root-password 123 \
--admin-password admin \
--no-mariadb-socket

bench --site dev.localhost set-config developer_mode 1
bench --site dev.localhost clear-cache
bench use dev.localhost

# Install easydocs app using GitHub token
if [ -n "$GITHUB_TOKEN" ]; then
    echo "Installing easydocs app with GitHub token..."
    bench get-app easydocs https://${GITHUB_TOKEN}@github.com/alex-3pi/easydocs.git #--branch ${EASYDOCS_BRANCH:-main} --no-depth
    bench --site dev.localhost install-app easydocs
else
    echo "ERROR: GITHUB_TOKEN not set. Please set your GitHub Personal Access Token."
    echo "Create one at: https://github.com/settings/tokens"
    echo "Then run: export GITHUB_TOKEN=your_token_here"
fi

### to fix git to access upstream repo all branches
git config remote.upstream.fetch '+refs/heads/*:refs/remotes/upstream/*' &&
git fetch upstream &&
git branch -r

cd workspace/frappe-bench/apps/easydocs/
yarn install
# for tailwind complie run
yarn run dev

# in other terminal run
docker exec -it frp-frappe-1 bash
bench start