# Tojjar v5 — Guide de Deploiement Production (OVH / Ubuntu)

---

## Prerequis serveur

- Ubuntu 22.04 LTS
- PHP 8.2+ avec extensions : `bcmath ctype curl fileinfo json mbstring openssl pdo pdo_mysql tokenizer xml zip gd redis opcache`
- MySQL 8.0+ ou MariaDB 10.6+
- Redis 7+
- Nginx 1.24+
- Node.js 20+ et npm
- Composer 2.x
- Git
- Certbot (SSL)

---

## 1. Preparation du serveur

```bash
sudo apt update && sudo apt upgrade -y

# PHP 8.2
sudo apt install -y software-properties-common
sudo add-apt-repository ppa:ondrej/php -y
sudo apt install -y php8.2 php8.2-fpm php8.2-mysql php8.2-redis php8.2-curl \
  php8.2-mbstring php8.2-xml php8.2-zip php8.2-gd php8.2-bcmath php8.2-opcache

# MySQL
sudo apt install -y mysql-server
sudo mysql_secure_installation

# Redis
sudo apt install -y redis-server
sudo systemctl enable --now redis-server

# Nginx
sudo apt install -y nginx
sudo systemctl enable --now nginx

# Node.js 20
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install -y nodejs

# Composer
curl -sS https://getcomposer.org/installer | php
sudo mv composer.phar /usr/local/bin/composer
```

---

## 2. Base de donnees

```sql
CREATE DATABASE tojjar_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'tojjar_user'@'localhost' IDENTIFIED BY 'MOT_DE_PASSE_FORT';
GRANT ALL PRIVILEGES ON tojjar_db.* TO 'tojjar_user'@'localhost';
FLUSH PRIVILEGES;
```

---

## 3. Deploiement Backend Laravel

```bash
cd /var/www
sudo git clone https://github.com/votre-repo/tojjar.git tojjar
cd /var/www/tojjar/backend

# Permissions
sudo chown -R www-data:www-data /var/www/tojjar
sudo chmod -R 755 /var/www/tojjar
sudo chmod -R 775 storage bootstrap/cache

# Dependances PHP
composer install --no-dev --optimize-autoloader

# Configuration
cp .env.example .env
# IMPORTANT : remplir toutes les valeurs (DB, Redis, ANTHROPIC_API_KEY, BREVO_API_KEY...)
sudo nano .env

# Cle application
php artisan key:generate

# Migrations + Seeders
php artisan migrate --force
php artisan db:seed --force
php artisan tojjar:seed-shipping

# Storage public
php artisan storage:link

# Caches production
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan event:cache
php artisan optimize
```

---

## 4. Deploiement Frontend React

```bash
cd /var/www/tojjar/frontend

# Verifier que .env.local est configure (VITE_API_URL, VITE_REVERB_HOST, etc.)
cat .env.local

npm install
npm run build
# Fichiers generes dans /var/www/tojjar/frontend/dist
```

---

## 5. Configuration Nginx (PHP-FPM)

```nginx
# /etc/nginx/sites-available/tojjar

# Redirection HTTP -> HTTPS
server {
    listen 80;
    server_name tojjar.tn www.tojjar.tn;
    return 301 https://$host$request_uri;
}

# Serveur principal HTTPS
server {
    listen 443 ssl http2;
    server_name tojjar.tn www.tojjar.tn;

    ssl_certificate     /etc/letsencrypt/live/tojjar.tn/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/tojjar.tn/privkey.pem;
    ssl_protocols       TLSv1.2 TLSv1.3;

    # Frontend React (SPA)
    root /var/www/tojjar/frontend/dist;
    index index.html;

    location / {
        try_files $uri $uri/ /index.html;
    }

    # Backend API Laravel (PHP-FPM)
    location ~ ^/(api|sanctum|storage) {
        alias /var/www/tojjar/backend/public;
        try_files $uri $uri/ @laravel;

        location ~ \.php$ {
            fastcgi_pass unix:/var/run/php/php8.2-fpm.sock;
            fastcgi_param SCRIPT_FILENAME /var/www/tojjar/backend/public$fastcgi_script_name;
            include fastcgi_params;
        }
    }

    location @laravel {
        fastcgi_pass unix:/var/run/php/php8.2-fpm.sock;
        fastcgi_param SCRIPT_FILENAME /var/www/tojjar/backend/public/index.php;
        include fastcgi_params;
    }

    # Fichiers storage Laravel
    location /storage/ {
        alias /var/www/tojjar/backend/storage/app/public/;
    }

    # En-tetes securite
    add_header X-Frame-Options "SAMEORIGIN";
    add_header X-Content-Type-Options "nosniff";
    add_header X-XSS-Protection "1; mode=block";
    add_header Referrer-Policy "strict-origin-when-cross-origin";

    # Compression Gzip
    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml;
    gzip_min_length 1024;

    # Cache statique 1 an
    location ~* \.(jpg|jpeg|png|gif|ico|css|js|woff2|svg)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
}

# Sous-domaine n8n
server {
    listen 443 ssl http2;
    server_name n8n.tojjar.tn;

    ssl_certificate     /etc/letsencrypt/live/tojjar.tn/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/tojjar.tn/privkey.pem;

    location / {
        proxy_pass http://127.0.0.1:5678;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/tojjar /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
```

---

## 6. SSL Let's Encrypt

```bash
sudo apt install -y certbot python3-certbot-nginx
# Certificat wildcard couvrant tojjar.tn, www.tojjar.tn, n8n.tojjar.tn
sudo certbot --nginx -d tojjar.tn -d www.tojjar.tn -d n8n.tojjar.tn
```

---

## 7. Services systemd

### Service API Laravel (si PHP-FPM n'est pas utilise)

```bash
sudo nano /etc/systemd/system/tojjar-api.service
```

```ini
[Unit]
Description=Tojjar Laravel API
After=network.target mysql.service redis.service

[Service]
User=www-data
WorkingDirectory=/var/www/tojjar/backend
ExecStart=/usr/bin/php artisan serve --host=127.0.0.1 --port=8000
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

### Service Queue Worker

```bash
sudo nano /etc/systemd/system/tojjar-queue.service
```

```ini
[Unit]
Description=Tojjar Queue Worker
After=network.target redis.service

[Service]
User=www-data
WorkingDirectory=/var/www/tojjar/backend
ExecStart=/usr/bin/php artisan queue:work redis --queue=marketing,analytics,default --tries=3 --sleep=3 --max-jobs=500
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

### Service WebSocket (Laravel Reverb)

```bash
sudo nano /etc/systemd/system/tojjar-reverb.service
```

```ini
[Unit]
Description=Tojjar Laravel Reverb WebSocket
After=network.target

[Service]
User=www-data
WorkingDirectory=/var/www/tojjar/backend
ExecStart=/usr/bin/php artisan reverb:start --host=127.0.0.1 --port=8080
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now tojjar-queue
sudo systemctl enable --now tojjar-reverb
# si artisan serve utilise (hors PHP-FPM) :
# sudo systemctl enable --now tojjar-api
```

---

## 8. Cron — Scheduler Laravel

```bash
sudo crontab -e -u www-data
# Ajouter la ligne suivante :
* * * * * cd /var/www/tojjar/backend && php artisan schedule:run >> /dev/null 2>&1
```

---

## 9. Docker (alternative au deploiement manuel)

```bash
cd /var/www/tojjar
cp backend/.env.example backend/.env
# Remplir le .env (DB_PASSWORD, ANTHROPIC_API_KEY, BREVO_API_KEY, etc.)
nano backend/.env

docker-compose up -d
```

Services lances par Docker Compose :
- `mysql`   — Base de donnees (port 3306 interne)
- `redis`   — Cache et queues (port 6379 interne)
- `backend` — Laravel (port 8000)
- `frontend`— React/Nginx (port 3000)
- `n8n`     — Automation (port 5678, accessible via n8n.tojjar.tn)
- `reverb`  — WebSockets (port 8080 interne)

---

## 10. Verification post-deploiement

```bash
# Status des services
sudo systemctl status nginx tojjar-queue tojjar-reverb redis-server mysql

# Logs Laravel
tail -f /var/www/tojjar/backend/storage/logs/laravel.log

# Test API public
curl https://tojjar.tn/api/sliders
curl https://tojjar.tn/api/categories

# Test API authentification
curl -s -X POST https://tojjar.tn/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@tojjar.tn","password":"Admin@123456"}' | jq .

# Test frontend
curl -I https://tojjar.tn
```

---

## 11. Commandes post-deploiement utiles

```bash
# Regenerer les caches
php artisan optimize:clear && php artisan optimize

# Voir toutes les routes
php artisan route:list

# Seeder les transporteurs (si pas fait)
php artisan tojjar:seed-shipping

# Lancer le digest marketing manuellement
php artisan marketing:send-digest

# Generer les rapports IA manuellement
php artisan marketing:generate-reports

# Campagnes anniversaire
php artisan tojjar:birthday-campaigns

# Verifier la queue
php artisan queue:monitor
```
