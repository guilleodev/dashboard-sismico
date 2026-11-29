# Memoria del proyecto: Dashboard Sísmico

## 1. Resumen

Dashboard Sísmico es un entorno de análisis y visualización de terremotos. Un contenedor Jupyter lee la base de datos PostgreSQL del Observatorio Sísmico (proyecto aparte que recoge eventos de USGS y EMSC) y genera un dashboard interactivo (filtros, mapa con globo 3D, gráficas y tabla) en un único HTML. El trabajo se desarrolló primero en local y después se desplegó en una instancia de AWS, a la que se accede de forma remota y segura mediante SSH, sin exponer ningún servicio a Internet.

**Resultado:** el mismo cuaderno de análisis se ejecuta contra la base local y contra la base alojada en AWS, con idénticos resultados (18.302 eventos del catálogo de 2025).

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Infraestructura local: Jupyter en Docker conectado a PostgreSQL | Completada |
| 2 | Análisis de datos y dashboard interactivo | Completada |
| 3 | AWS: instancia EC2 y acceso SSH seguro | Completada |
| 4 | AWS: Docker, PostgreSQL con datos y Jupyter | Completada |
| 5 | Trabajo remoto: túneles SSH y editor remoto | Completada |
| 6 | Automatización (scripts Bash), documentación y rediseño del dashboard | Completada (extras opcionales pendientes de confirmar) |

## 2. Arquitectura

```text
 Equipo local                                          AWS (EC2, Ubuntu 24.04)
 ────────────                                          ───────────────────────
 Editor (VS Code, Remote - SSH) ─┐
 Navegador (JupyterLab) ─────────┼─ túnel SSH cifrado ─►  puerto 22 (solo desde la IP del usuario)
                                 │                              │
                                 │                              ▼
                                 │                       Docker Compose
                                 │                        ├─ PostgreSQL 17   (127.0.0.1:5432)
                                 │                        └─ Jupyter         (127.0.0.1:8888)
```

Principios de diseño:
- **Superficie mínima:** el único puerto accesible desde Internet es el 22, y solo desde una IP.
- **Servicios internos:** PostgreSQL y Jupyter escuchan únicamente en `127.0.0.1` dentro del servidor y se alcanzan por túnel SSH.
- **Mínimo privilegio:** el dashboard accede con un usuario de solo lectura.
- **Reproducibilidad:** imágenes y dependencias fijadas, configuración en archivos versionados y secretos fuera del repositorio.

## 3. Fase 1 · Infraestructura local

**Objetivo.** Ejecutar Jupyter en un contenedor Docker conectado a la base PostgreSQL del Observatorio y usarlo desde el editor.

**Implementación**
- `Dockerfile`: imagen oficial `quay.io/jupyter/datascience-notebook` fijada por *digest*, con las dependencias de `requirements.txt` (`psycopg[binary]` y `plotly`, en versión exacta).
- `compose.yaml`: servicio `jupyter` publicado solo en `127.0.0.1:8888` y unido a la red Docker externa del Observatorio, de modo que alcanza la base por el nombre de host `postgres`.
- Credenciales y token de Jupyter en un `.env` no versionado; `.env.example` documenta las variables. El token es fijo para que la configuración del editor sobreviva a la recreación del contenedor.
- `notebooks/01_pruebas_conexion.ipynb`: comprobación de la conexión, esquemas y recuentos.

**Verificación.** Configuración válida, recreación del entorno desde cero correcta, el servidor rechaza peticiones sin token (403) y las acepta con él (200), y el cuaderno de pruebas se ejecuta sin errores.

## 4. Fase 2 · Análisis y dashboard

**Objetivo.** Un cuaderno que extraiga, valide y analice los datos y produzca un dashboard interactivo exportable.

**Flujo:** PostgreSQL → SQL (`psycopg`) → DataFrame → EDA y limpieza → KPIs → plantilla HTML (Plotly.js) → HTML.

**Implementación** (`notebooks/dashboard_sismico.ipynb`)
- Extracción con `ORIGEN` configurable: `historico` (catálogo USGS de 2025, magnitud ≥ 4, 18.302 eventos) o `live` (flujo USGS + EMSC en tiempo real, excluyendo eventos retirados). Los orígenes no se mezclan porque pueden contener el mismo terremoto con identificadores distintos.
- Conexión con sesión de solo lectura y unión con `geo.pais` para mostrar el nombre del país.
- Análisis exploratorio, validaciones (identificadores únicos, coordenadas válidas, nulos) y KPIs.
- Dashboard interactivo generado a partir de una plantilla HTML (`notebooks/dashboard_plantilla.html`) a la que el cuaderno inserta los datos ya limpios. Tema oscuro con la paleta de la web del Observatorio y diseño adaptable a móvil. Incluye animaciones continuas (pulsos sobre los mayores terremotos, barrido de radar, giro del globo en reposo, reloj UTC y sismógrafo en la barra, contadores que se animan al filtrar).
- Cuadro de mando que cabe en una sola pantalla (sin scroll en 1280×720 o más), con panel lateral de filtros que muestran el peso de cada opción: magnitud mínima, clases de profundidad (las mismas que usa la web del Observatorio), mes y país. Se aplican a todo a la vez y se cruzan entre sí.
- Seis indicadores con contexto y variación frente al total cuando hay filtros activos, y un resumen automático en una frase con los datos filtrados (volumen, mayor evento, probables réplicas, país dominante y reparto por profundidad).
- Mapa propio dibujado en canvas (plano Natural Earth o globo 3D) que mueve los 18.302 puntos con fluidez, con zoom, arrastre, tarjeta de detalle y reproducción temporal del periodo. El resto de visuales: ranking de países, mayores terremotos, actividad diaria por magnitud (con selección de periodo), relación frecuencia–magnitud de Gutenberg–Richter con estimación del valor b y magnitud frente a profundidad.
- Página «Eventos» con la tabla completa, búsqueda y ordenación, como alternativa accesible a las gráficas. Conclusiones generadas con los valores reales.
- Exportación a `notebooks/dashboard_sismico_historico.html`, un único archivo (≈ 1,4 MB) que lleva los datos dentro y carga Plotly.js, d3-geo, topojson y el mapa base desde CDN.

**Resultados del histórico 2025:** 18.302 eventos; magnitud máxima 8,8 (península de Kamchatka, 29/07/2025) y media 4,51; 2.129 eventos de magnitud ≥ 5; profundidad media 72,4 km y mediana 20,9 km; 87 países identificados; mes de mayor actividad: julio, por las réplicas del terremoto de Kamchatka.

**Limitaciones de los datos**
- El histórico es un catálogo de magnitud ≥ 4, no completo.
- Solo el 21,6 % de los eventos tiene país asignado; el ranking se calcula sobre ese subconjunto.
- Conviven tipos de magnitud (`mb`, `mww`, `ml`…) no estrictamente comparables.
- Las fechas están en UTC y el HTML exportado es una instantánea que no se actualiza solo.

## 5. Fase 3 · AWS: instancia y acceso seguro

**Objetivo.** Disponer de un servidor accesible únicamente por su propietario y verificar su identidad antes de confiar en él.

El trabajo se realizó desde la consola web de AWS (entorno AWS Academy Learner Lab, región us-east-1).

| Elemento | Configuración |
|---|---|
| Instancia | `t3.small` (2 vCPU, 2 GB de RAM), Ubuntu Server 24.04 LTS |
| Almacenamiento | 20 GiB gp3 |
| Grupo de seguridad | Una única regla de entrada: SSH (22) solo desde la IP del usuario (`/32`) |
| Autenticación | Par de claves RSA; la clave privada (`.pem`) permanece en el equipo local con permisos restringidos |
| Metadatos | IMDSv2 obligatorio |

- Una sola EC2 hace de punto de entrada y aloja los servicios, por simplicidad y coste. Los puertos 5432 y 8888 no se abren en el grupo de seguridad.
- **Verificación de la huella del servidor:** la huella ED25519 obtenida del registro del sistema de la instancia (canal independiente) se comparó con la mostrada por SSH en la primera conexión antes de aceptarla.
- La IP pública cambia al detener y arrancar la instancia; el acceso se actualiza con la nueva dirección.

## 6. Fase 4 · AWS: servicios y datos

**Objetivo.** Desplegar PostgreSQL y Jupyter en el servidor, cargar los datos y restringir el acceso de la aplicación.

1. **Docker.** Instalado desde el repositorio oficial con verificación de la clave de firma; el usuario `ubuntu` se añade al grupo `docker`.
2. **Código.** El repositorio era privado, por lo que el servidor lo clona con una *deploy key* de solo lectura generada en el propio servidor.
3. **Despliegue autónomo (`compose.aws.yaml`).** PostgreSQL 17.11 con volumen persistente y *healthcheck*, y Jupyter, ambos publicados solo en `127.0.0.1` y con `restart: unless-stopped`. Es independiente del `compose.yaml` local, que depende de la red del Observatorio.
4. **Secretos.** `.env` generado en el servidor con `openssl rand -hex 24` y permisos `600`; no pasan por el repositorio.
5. **Carga de datos.** Volcado selectivo de los esquemas `historico` y `geo` (`pg_dump -Fc`), copia por `scp` y restauración con `pg_restore --single-transaction --exit-on-error`. Los recuentos coinciden con la base local: `historico.evento` 18.302, `geo.pais` 177, `historico.archivo` 12, `historico.consulta` 12, `geo.catalogo` 1, `historico.cuarentena` 0.
6. **Usuario de solo lectura** (`sql/02_usuario_solo_lectura_aws.sql`). Rol `dashboard_ro` con `SELECT` sobre `historico.evento` y `geo.pais`, `default_transaction_read_only = on` y contraseña pasada como variable de `psql` para que no quede en ningún archivo. Jupyter usa este usuario, no el administrador.

**Verificación.** Un `DELETE` con `dashboard_ro` falla por falta de permisos; `ss -tlnp` muestra 5432 y 8888 solo en `127.0.0.1`; los recuentos de filas coinciden con los de origen.

## 7. Fase 5 · Trabajo remoto

**Objetivo.** Usar el Jupyter y la base de AWS desde el equipo local sin exponerlos.

- **Túneles SSH** (`-N -L`): el puerto local 18888 reenvía al 8888 del servidor (Jupyter) y el 15432 al 5432 (PostgreSQL). Se usan puertos locales altos para no colisionar con los servicios locales. Todo el tráfico viaja cifrado por la única conexión SSH al puerto 22.
- **Editor remoto.** VS Code con la extensión *Remote - SSH* y un alias en `~/.ssh/config` (plantilla en `ssh/config.example`). El kernel del cuaderno es el Jupyter del contenedor (`http://127.0.0.1:8888` visto desde el servidor), no el Python del sistema.
- **Memoria.** Con 2 GB de RAM, PostgreSQL, Jupyter y el servidor de VS Code no cabían a la vez y la extensión remota se interrumpía. Se añadieron 2 GB de *swap* persistente (`/swapfile` en `/etc/fstab`).

**Verificación.** `dashboard_sismico.ipynb` se ejecuta de principio a fin en AWS, tanto desde el navegador (por el túnel) como desde VS Code, y obtiene los mismos 18.302 eventos que en local.

## 8. Seguridad

| Capa | Mecanismo |
|---|---|
| Red | Grupo de seguridad: solo el puerto 22, solo desde una IP |
| Identidad del cliente | Autenticación por clave privada SSH |
| Identidad del servidor | Huella verificada en la primera conexión |
| Confidencialidad | Canal SSH cifrado para todo el tráfico |
| Servicios internos | PostgreSQL y Jupyter solo en `127.0.0.1`; Jupyter protegido por token |
| Privilegios | Usuario de base de datos de solo lectura; *deploy key* de solo lectura para GitHub |
| Secretos | `.env` y `.pem` con permisos restringidos y excluidos del repositorio |

## 9. Incidencias y soluciones

| Incidencia | Causa | Solución |
|---|---|---|
| El `compose.yaml` local no funcionaba en AWS | Depende de la red externa del Observatorio | `compose.aws.yaml` autónomo con su propio PostgreSQL |
| El script SQL original no valía en AWS | Daba permisos sobre el esquema `live`, inexistente en el servidor | `sql/02_usuario_solo_lectura_aws.sql` |
| `git clone` pedía credenciales | Repositorio privado | *Deploy key* de solo lectura |
| La extensión remota se interrumpía | RAM insuficiente (1,9 GB, sin *swap*) | 2 GB de *swap* persistente |
| El selector de kernel solo ofrecía el Python del sistema | Faltaban las extensiones Python y Jupyter en el servidor | Instalarlas en el host remoto y usar *Existing Jupyter Server* |
| La IP cambia al reiniciar | No hay IP fija | Actualizar `HostName` en el alias; revisar la huella |

## 10. Estructura del repositorio

| Ruta | Contenido |
|---|---|
| `Dockerfile`, `requirements.txt` | Imagen de Jupyter con dependencias fijadas |
| `compose.yaml` | Entorno local, unido a la red del Observatorio |
| `compose.aws.yaml` | Despliegue autónomo en el servidor de AWS |
| `notebooks/` | Cuaderno de pruebas, cuaderno del dashboard, plantilla del dashboard y HTML exportado |
| `sql/` | Scripts del usuario de solo lectura (local y AWS) |
| `ssh/config.example` | Plantilla de configuración SSH y túneles |
| `scripts/conectar.sh` | Script Bash que verifica la huella del servidor y abre los túneles |
| `scripts/actualizar-ip.sh` | Script Bash que escribe la IP pública nueva de la instancia en `~/.ssh/config` |
| `.env.example` | Variables de entorno necesarias, sin valores |

## 11. Fase 6 · Automatización y rediseño del dashboard

**Hecho.** `scripts/conectar.sh` valida la IP y la clave, muestra la huella ED25519 del servidor y exige confirmarla contra la de la consola de AWS antes de guardarla en `known_hosts`, y abre los túneles a Jupyter (18888) y PostgreSQL (15432). Con `StrictHostKeyChecking=yes`, un cambio posterior de huella hace que SSH rechace la conexión. El bloque `observatorio-tunel` de `ssh/config.example` ofrece la misma funcionalidad sin script y se ha probado. Ambos se verificaron comprobando que los dos puertos locales aceptan conexiones.

**Hecho (IP).** `scripts/actualizar-ip.sh` escribe la IP pública nueva en los bloques `observatorio-aws` y `observatorio-tunel` de `~/.ssh/config`, con copia de seguridad, porque la IP cambia en cada arranque de la instancia. El flujo para retomar el trabajo (iniciar la instancia, actualizar la IP, abrir los túneles) y para apagarlo está documentado en el README.

**Hecho (dashboard).** Se rehízo en una plantilla HTML de una sola pantalla (ver fase 2): filtros laterales, indicadores con variación, resumen automático, mapa propio en canvas sin retardos, reproducción temporal y animaciones continuas de panel en funcionamiento (pulsos sobre los grandes terremotos, barrido de radar, giro automático del globo, reloj UTC y sismógrafo). Las animaciones se desactivan con la preferencia del sistema «reducir movimiento».

**Pendiente (opcional, a la espera de confirmar el alcance).**

- Generar la clave en local e instalar la pública desde el propio script.
- **VPN: no implementada.** La superficie expuesta ya es mínima (solo el puerto 22, solo desde una IP) y una VPN propia (por ejemplo WireGuard en la propia instancia) seguiría necesitando un puerto abierto a Internet, el de la VPN, a cambio de más configuración y del riesgo de perder el acceso si falla. Queda como mejora futura: abrir solo el puerto UDP de WireGuard en el grupo de seguridad y entrar por SSH a la IP privada de la VPN.
- Publicación del HTML estático en Netlify (sitio propio o integrado en el del Observatorio).
- Mejoras posibles: IP elástica y una instancia con más memoria.

## 12. Conclusiones

El proyecto demuestra un flujo completo: del análisis local con Docker al despliegue en la nube con acceso remoto restringido. Las decisiones clave fueron cerrar todos los puertos salvo SSH, tunelizar los servicios internos, aplicar mínimo privilegio en base de datos y repositorio, y verificar cada fase con comprobaciones objetivas (recuentos idénticos, escritura rechazada, puertos solo en loopback).
