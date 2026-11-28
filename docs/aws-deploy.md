# Despliegue en AWS: API en EC2 + front en S3

Repo: `https://github.com/os-devsec/edutech26-t3-oreo.git` (rama `main`).
La API vive en `src/` (`main.py`, `requirements.txt`); el front en `src/web/` (`dist/` es el sitio estático).

## 0. Antes de tocar AWS (local)

Los cambios actuales están sin commit. EC2 clona desde GitHub, así que primero hay que publicarlos:

```bash
git status --short
git add -A
git commit -m "Radar: consulta completa y panel unificado"
git push origin main
```

`.env` y `.env.*` están en `.gitignore`: las credenciales **no** se suben.

## 1. EC2 para la API

### 1.1 Crear la instancia

- Ubuntu 24.04 LTS, `t3.small` (2 GB) o `t3.micro` solo para demo.
- Security group: SSH (22) solo desde tu IP; HTTP (80) y HTTPS (443) desde `0.0.0.0/0`.
- Asocia un **Elastic IP** para que la IP no cambie al reiniciar.
- Crea un DNS (Route 53 o el proveedor que uses): `api.tudominio.com` → Elastic IP.

### 1.2 Conectar e instalar base

```bash
ssh -i ~/llave.pem ubuntu@<IP_PUBLICA>

sudo apt update && sudo apt upgrade -y
sudo apt install -y git python3-venv python3-pip nginx curl
```

### 1.3 Configurar Git dentro de la EC2

Con HTTPS (recomendado si no quieres manejar llaves SSH): crea un Personal Access Token en GitHub con permiso `repo` y guárdalo con el helper:

```bash
git config --global user.name "Tu Nombre"
git config --global user.email "tu@correo.com"
git config --global init.defaultBranch main
git config --global credential.helper store

git clone https://github.com/os-devsec/edutech26-t3-oreo.git /home/ubuntu/colegio360
# usuario: os-devsec ; password: <PEGA_AQUI_EL_PAT>
```

Alternativa con SSH: `ssh-keygen -t ed25519 -C "tu@correo.com"`, copia `~/.ssh/id_ed25519.pub` como *deploy key* del repo y clona `git@github.com:os-devsec/edutech26-t3-oreo.git`.

Verificación: `cd /home/ubuntu/colegio360 && git remote -v && git log -1 --oneline`.

### 1.4 Entorno y dependencias

```bash
cd /home/ubuntu/colegio360/src
python3 -m venv .venv
source .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt
```

Crea `/home/ubuntu/colegio360/src/.env` (nunca versionado):

```dotenv
APP_ENV=production
APP_NAME=Colegio 360 API
APP_URL=https://api.tudominio.com
DATABASE_URL=postgresql://<usuario>:<password>@<host-pooler>:6543/postgres
INTERNAL_API_TOKEN=<token-largo-y-aleatorio>
CORS_ORIGINS=https://<dominio-cloudfront-o-s3>
```

Usa el **pooler** de Supabase ( Transaction pooler, puerto 6543 ) para la API. `chmod 600 .env`.

El default de `CORS_ORIGINS` es `*`, válido para la demo local; en producción pon solo el dominio del front.

### 1.5 Servicio systemd

`/etc/systemd/system/colegio360-api.service`:

```ini
[Unit]
Description=Colegio 360 API (FastAPI)
After=network.target

[Service]
User=ubuntu
Group=ubuntu
WorkingDirectory=/home/ubuntu/colegio360/src
EnvironmentFile=/home/ubuntu/colegio360/src/.env
ExecStart=/home/ubuntu/colegio360/src/.venv/bin/uvicorn main:app --host 127.0.0.1 --port 8000
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now colegio360-api
sudo journalctl -u colegio360-api -f
```

### 1.6 Nginx + HTTPS

`/etc/nginx/sites-available/colegio360`:

```nginx
server {
    listen 80;
    server_name api.tudominio.com;

    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

```bash
sudo ln -s /etc/nginx/sites-available/colegio360 /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx

sudo apt install -y certbot python3-certbot-nginx
sudo certbot --nginx -d api.tudominio.com
```

Verifica: `curl https://api.tudominio.com/health` y `curl https://api.tudominio.com/ready`.

### 1.7 Actualizar la API en el futuro

```bash
cd /home/ubuntu/colegio360
git pull origin main
source src/.venv/bin/activate
pip install -r src/requirements.txt
sudo systemctl restart colegio360-api
```

## 2. Front estático en S3 + CloudFront

### 2.1 Build con la URL de la API

En tu máquina (Vite inyecta la variable **en tiempo de build**):

```bash
cd src/web
npm ci
VITE_API_URL=https://api.tudominio.com npm run build
```

El resultado queda en `src/web/dist/`.

### 2.2 Bucket S3

1. Crea el bucket `colegio360-front-<tu-sufijo>` en la región que prefieras.
2. Para el demo rápido: desactiva *Block all public access*, activa *Static website hosting* con índice `index.html`, y aplica una bucket policy de lectura pública. La URL será HTTP (`http://<bucket>.s3-website-<region>.amazonaws.com`).
3. Recomendado: deja el bucket **privado** y sirve por CloudFront con Origin Access Control (OAC). Así tienes HTTPS y no expones el bucket.

Sube el build:

```bash
aws configure   # una sola vez, con un usuario/rol con permisos de S3
aws s3 sync dist/ s3://colegio360-front-<tu-sufijo>/ --delete
```

### 2.3 CloudFront (recomendado)

- Origin: el bucket S3 con OAC (o el endpoint de website si usaste hosting estático).
- Default root object: `index.html`.
- Custom error response: 403/404 → `/index.html` con código 200 (útil para rutas SPA).
- Viewer protocol policy: *Redirect HTTP to HTTPS*.
- Anota el dominio `https://dXXXXXXXX.cloudfront.net` (o asóciale `app.tudominio.com` con certificado ACM en `us-east-1`).

**Importante:** ese dominio debe estar en `CORS_ORIGINS` de la EC2. Si cambias el dominio, edita `.env`, `sudo systemctl restart colegio360-api`.

## 3. n8n

El workflow `n8n/06_radar_permanencia_diario.json` apunta hoy a `http://api:8000/api/v1/radar/calculate` (nombre de contenedor local). Cámbialo a:

```text
https://api.tudominio.com/api/v1/radar/calculate
```

con el header `Authorization: Bearer <INTERNAL_API_TOKEN>`. Lo mismo para los endpoints `/api/pensiones/por-vencer` y `/api/notificaciones` si los usan otros flujos.

Para los botones “Generar reporte general/individual”: importa `n8n/colegio/08_reporte_radar.json`, levanta Gotenberg junto a n8n y define en `src/.env` de la EC2 `N8N_REPORT_WEBHOOK_URL` y `N8N_WEBHOOK_SECRET`. Pasos en `src/docs/radar-permanencia.md` §6 y `n8n/README.md`.

## 4. Checklist de verificación

- [ ] `https://api.tudominio.com/health` → `{"status":"ok","env":"production"}`.
- [ ] `https://api.tudominio.com/api/v1/radar/summary` → 205 familias, `fecha_datos=2025-12-19`.
- [ ] Front HTTPS carga, pestaña “Radar de permanencia” muestra 205 familias y paginación.
- [ ] “Ver señales” abre el desglose con fórmulas y el botón individual deshabilitado.
- [ ] Salto radar → promesas filtra por `caso_id` y muestra la promesa pendiente del caso 11.
- [ ] Desde la consola del navegador no hay errores de CORS ni de mixed content.
- [ ] `sudo journalctl -u colegio360-api -n 50` sin tracebacks.

## 5. Notas de seguridad para después del hackathon

- La demo no tiene login: cualquier persona con la URL puede leer y editar. Añade autenticación antes de exponer datos reales.
- Guarda `DATABASE_URL` y `INTERNAL_API_TOKEN` en SSM Parameter Store/Secrets Manager en vez de un `.env` plano.
- Restringe SSH a tu IP y considera AWS Systems Manager Session Manager para no abrir el puerto 22.
- No subas `.env`, llaves `.pem` ni `dist/` al repositorio (ya están ignorados).
