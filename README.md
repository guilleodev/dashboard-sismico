# Dashboard Sísmico

Entorno Jupyter en Docker que lee la base PostgreSQL del Observatorio Sísmico (un proyecto aparte que recoge terremotos de USGS y EMSC; no se incluye aquí) y genera un dashboard interactivo con Plotly.

```text
Cursor / navegador ── localhost:8888 ──► Jupyter (contenedor) ── red Docker ──► postgres:5432
```

## Fases del proyecto

Objetivo: analizar los terremotos del Observatorio con Python y un dashboard interactivo, primero en local y después sobre una instancia en AWS, accediendo de forma remota y segura. El orden sigue lo planteado en clase: primero Jupyter en Docker conectado a la base de datos, después la infraestructura en AWS con un bastión.

| Fase | Objetivo | Entregable | Estado |
|---|---|---|---|
| 1 | Infraestructura local | Jupyter en Docker conectado a PostgreSQL y usado desde el editor (Cursor) | Completada |
| 2 | Análisis y dashboard | Cuaderno con extracción, limpieza, KPIs y dashboard Plotly exportable a HTML | Completada |
| 3 | AWS: instancia y acceso seguro | EC2 creada con grupo de seguridad cerrado (solo SSH desde mi IP), par de claves, huella del servidor verificada y primera conexión SSH | Completada |
| 4 | AWS: servicios y datos | Docker, PostgreSQL con `historico` y `geo` cargados, usuario de solo lectura y Jupyter, sin puertos abiertos a Internet | Completada |
| 5 | Trabajo remoto | Túneles a 5432 y 8888, editor conectado por SSH y cuaderno de la fase 2 ejecutado contra la base de AWS | Completada |
| 6 | Automatización y extras | Script Bash de despliegue y túneles; opcionalmente VPN y publicación en Netlify | Pendiente |

### Fase 1 · Infraestructura local
Jupyter en un contenedor Docker, en la misma red que PostgreSQL, y el editor usándolo como kernel. Se verifica con `notebooks/01_pruebas_conexion.ipynb`.

### Fase 2 · Análisis y dashboard
`notebooks/dashboard_sismico.ipynb`: SQL con `psycopg` → DataFrame → EDA y limpieza → KPIs → Plotly → HTML. Se trabaja con el histórico de 2025.

### Fase 3 · AWS: instancia y acceso seguro
Se hizo desde la consola web de AWS (Learner Lab de AWS Academy, región us-east-1), sin código.
- Una sola EC2 hace de bastión de red y aloja los servicios (más simple y barata que dos instancias): `t3.small`, Ubuntu Server 24.04 LTS, disco de 20 GiB gp3.
- Grupo de seguridad cerrado: solo el puerto 22 (SSH) y solo desde mi IP. Los puertos 5432 y 8888 no se abren.
- Par de claves RSA creado en la consola: la privada (`.pem`) se queda en el equipo local con permisos restringidos y nunca se sube al repositorio; la pública la instala AWS en el servidor.
- **Huella digital** del servidor comprobada antes de confiar en él: la ED25519 del registro del sistema de la instancia coincide con la que muestra SSH en la primera conexión.
- La IP pública cambia cada vez que se detiene y se arranca la instancia.

### Fase 4 · AWS: servicios y datos
- Instalar Docker, clonar el repositorio (privado, con una *deploy key* de solo lectura) y levantar `compose.aws.yaml` con PostgreSQL (5432) y Jupyter (8888), escuchando solo en local. Es un compose autónomo: no depende de la red del Observatorio.
- Cargar los datos: volcado selectivo de los esquemas `historico` y `geo` (el backup completo es muy pesado y no hace falta), comprobando que los recuentos coinciden con la base local. Alternativa: dejar la ingesta en directo encendida unos días.
- Crear el usuario de PostgreSQL con permisos reales de solo lectura (`sql/02_usuario_solo_lectura_aws.sql`, la versión de AWS del script anterior, sin el esquema `live`) para que el dashboard no use el superusuario. En el servidor, Jupyter se conecta con él: sus credenciales están en el `.env` del servidor (`DASHBOARD_RO_USER`, `DASHBOARD_RO_PASSWORD`).
- Resultado verificado: los recuentos de filas coinciden con la base local, un `DELETE` con el usuario de solo lectura falla y los puertos 5432 y 8888 solo escuchan en `127.0.0.1`.

### Fase 5 · Trabajo remoto
- Túneles cifrados (`ssh -i clave.pem -N -L ...`) hacia los puertos 8888 y 5432 del servidor, sin exponerlos a Internet. En el portátil se usan los puertos 18888 y 15432 para no chocar con los servicios locales. La plantilla del acceso está en `ssh/config.example`.
- Editor conectado por SSH remoto: VS Code con la extensión *Remote - SSH* de Microsoft y un atajo en `~/.ssh/config`. Dentro de esa ventana, el kernel del cuaderno es el Jupyter del contenedor (`http://127.0.0.1:8888` desde el servidor), no el Python del sistema.
- Ejecutar `dashboard_sismico.ipynb` contra la base de AWS, tanto desde el navegador (por el túnel) como desde VS Code: 18.302 eventos, igual que en local. Es la prueba de que el proyecto funciona de punta a punta.
- Con 2 GB de RAM, PostgreSQL, Jupyter y VS Code Server no caben a la vez y la extensión remota se caía. Se resolvió añadiendo 2 GB de *swap* en el servidor (`/swapfile`, persistente en `/etc/fstab`).
- Cada vez que se arranca la instancia cambia la IP pública: hay que actualizar `HostName` en el atajo.

### Fase 6 · Automatización y extras
- Script Bash que crea la clave, instala la pública, comprueba la huella, abre los túneles y conecta.
- Opcionales: VPN para acceso privado, publicación del HTML estático en Netlify.

> **Nota:** el reparto en seis fases y la separación en dos proyectos (Observatorio y Dashboard) son decisiones propias, no requisitos del profesor.

## Requisitos
- Docker Desktop.
- El proyecto del Observatorio levantado (al menos `postgres`), que crea la red `observatorio_observatorio`.

## Puesta en marcha
1. Copiar `.env.example` a `.env` y rellenar usuario y contraseña (los mismos que el `.env` del Observatorio) y un `JUPYTER_TOKEN` propio (por ejemplo, la salida de `openssl rand -hex 24`). `.env` está en `.gitignore`.
2. Construir y arrancar:

```powershell
docker compose up -d --build jupyter
```

3. Abrir `http://127.0.0.1:8888/?token=<JUPYTER_TOKEN>` en el navegador, o en Cursor: *Select Kernel → Existing Jupyter Server* con esa misma URL. El token es fijo, así que la configuración de Cursor sobrevive a recrear el contenedor.

4. Abrir `notebooks/dashboard_sismico.ipynb` y ejecutar todas las celdas.

## Estructura
| Ruta | Contenido |
|---|---|
| `Dockerfile`, `requirements.txt` | Imagen de Jupyter (fijada por digest) con `psycopg` y `plotly` en versión fija |
| `compose.yaml` | Servicio `jupyter`, publicado solo en `127.0.0.1:8888`, unido a la red externa del Observatorio |
| `compose.aws.yaml` | Despliegue autónomo para el servidor de AWS: PostgreSQL 17 con volumen propio y Jupyter, ambos solo en `127.0.0.1`. Uso: `docker compose -f compose.aws.yaml up -d --build` |
| `notebooks/01_pruebas_conexion.ipynb` | Pruebas de conexión y exploración de esquemas |
| `notebooks/dashboard_sismico.ipynb` | EDA, limpieza, KPIs, dashboard y exportación |
| `notebooks/dashboard_sismico_historico.html` | Dashboard exportado con el histórico de 2025 (necesita internet para cargar Plotly desde CDN). La versión `_live` se genera al ejecutar con `ORIGEN = "live"` y no se versiona |
| `ssh/config.example` | Plantilla de `~/.ssh/config` con el atajo a la EC2 y los túneles a Jupyter y PostgreSQL (sin IP ni clave reales) |
| `sql/01_usuario_solo_lectura.sql` | Opcional: usuario con permisos solo de lectura |
| `sql/02_usuario_solo_lectura_aws.sql` | Usuario de solo lectura para el servidor de AWS (esquemas `historico` y `geo`, contraseña por variable de psql) |

## Origen de los datos
Se cambia con `ORIGEN` en el notebook:
- `historico`: catálogo USGS de 2025 (magnitud ≥ 4), 18.302 eventos. Es el origen estable para el análisis.
- `live`: flujo en tiempo real USGS + EMSC; crece con el tiempo. Se excluyen eventos `retirado`.

No se mezclan porque pueden contener el mismo terremoto con distinto identificador.

## Usuario de solo lectura (opcional)
El notebook abre la sesión con `default_transaction_read_only=on`, pero eso se puede desactivar y la conexión actual usa el superusuario. Para una protección real:

1. Editar la contraseña en `sql/01_usuario_solo_lectura.sql`.
2. Ejecutarlo contra la base del Observatorio:

```powershell
Get-Content sql/01_usuario_solo_lectura.sql | docker exec -i observatorio-postgres-1 psql -U <superusuario> -d observatorio
```

3. Poner `dashboard_ro` y su contraseña en el `.env` de este proyecto y recrear el contenedor (`docker compose up -d`).

## Precauciones
- No usar `docker compose down -v` en el proyecto del Observatorio: borraría el volumen `observatorio_pgdata`.
- El HTML exportado es una fotografía; para actualizarlo hay que volver a ejecutar el notebook.
