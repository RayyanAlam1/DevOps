#!/bin/bash
exec > >(tee /var/log/user-data.log|logger -t user-data -s 2>/dev/console) 2>&1

# Install software
amazon-linux-extras install -y lamp-mariadb10.2-php7.2 php7.2
yum update -y
yum install -y httpd mariadb-server mariadb php php-mysql wget

# Start services
systemctl start httpd
systemctl enable httpd
systemctl start mariadb
systemctl enable mariadb

# Secure MySQL
mysqladmin -u root password '${db_root_password}'
mysql -u root -p${db_root_password} <<EOF
DELETE FROM mysql.user WHERE User='';
DELETE FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost', '127.0.0.1', '::1');
DROP DATABASE IF EXISTS test;
DELETE FROM mysql.db WHERE Db='test' OR Db='test\\_%';
CREATE DATABASE wordpress;
CREATE USER 'wordpress'@'localhost' IDENTIFIED BY '${db_user_password}';
GRANT ALL PRIVILEGES ON wordpress.* TO 'wordpress'@'localhost';
FLUSH PRIVILEGES;
EOF

# Install WordPress
cd /var/www/html
wget https://wordpress.org/latest.tar.gz
tar -xzf latest.tar.gz
cp -r wordpress/* ./
rm -rf wordpress latest.tar.gz

# Configure WordPress
cp wp-config-sample.php wp-config.php
sed -i "s/database_name_here/wordpress/" wp-config.php
sed -i "s/username_here/wordpress/" wp-config.php
sed -i "s/password_here/${db_user_password}/" wp-config.php
echo "define('WP_HOME', 'http://\$_SERVER[\'HTTP_HOST\']');" >> wp-config.php
echo "define('WP_SITEURL', 'http://\$_SERVER[\'HTTP_HOST\']');" >> wp-config.php

# Set permissions
chown -R apache:apache /var/www/html
chmod -R 755 /var/www/html

# Add security keys
curl -s https://api.wordpress.org/secret-key/1.1/salt/ >> /tmp/salts
sed -i '/put your unique phrase here/d' wp-config.php
cat /tmp/salts >> wp-config.php
rm /tmp/salts

# Restart services
systemctl restart httpd