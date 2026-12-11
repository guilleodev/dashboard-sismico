# Dashboard Sísmico

**Todos los terremotos de magnitud 4 o más de 2025, en una sola pantalla.** Un dashboard interactivo generado con Python y Jupyter a partir de una base de datos PostgreSQL, publicado como página web y construido sobre una infraestructura en AWS a la que solo se entra por SSH.

### [▶ Abrir el dashboard](https://dashboard-sismico.netlify.app/) · [Cuaderno Jupyter](https://dashboard-sismico.netlify.app/cuaderno.html) · [Cómo está montado](https://dashboard-sismico.netlify.app/arquitectura.html) · [Versión con Metabase](https://dashboard-sismico.netlify.app/metabase.html)

![Recorrido por el dashboard: filtro por país y por magnitud, vista de globo y reproducción del año](docs/img/demo.gif)

## Qué es

Cada año se registran miles de terremotos, y en una tabla es difícil ver dónde ocurren, cuándo se concentran o a qué profundidad. Este proyecto convierte el catálogo de 2025 en una página que responde a esas preguntas de un vistazo y que permite filtrar sin saber programar.

**Objetivo:** responder de un vistazo dónde, cuándo, con qué fuerza y a qué profundidad hubo terremotos en 2025. **Para quién:** divulgación (público general, estudiantes y docentes).

Parte del [Observatorio Sísmico](https://github.com/guilleodev/observatorio-sismico), un proyecto aparte que recoge terremotos de USGS y EMSC y los guarda en PostgreSQL (no se incluye aquí). **Dashboard Sísmico** es la parte de análisis: lee esa base, limpia y resume los datos en un cuaderno de Jupyter y genera un único archivo HTML. Para verlo no hay que instalar nada ni tener ningún servidor encendido; solo hace falta conexión a internet.

Es un proyecto de la asignatura de Big Data del Máster en IA y Big Data, y cubre el recorrido completo: de la base de datos al resultado publicado, pasando por contenedores, la nube y el acceso remoto seguro.

### El año 2025 en cifras

| Terremotos (M ≥ 4) | Magnitud máxima | De magnitud ≥ 5 | De magnitud ≥ 7 | Profundidad mediana | Superficiales (< 70 km) |
|:---:|:---:|:---:|:---:|:---:|:---:|
| **18.302** | **8,8** (Kamchatka, 29/07) | **2.129** | **16** | **20,9 km** | **74,8 %** |

Julio fue el mes con más actividad (14,7 % del año), por las réplicas del gran terremoto de Kamchatka.

## Qué se puede hacer en el dashboard

- **Filtrar** por magnitud, profundidad, mes y país. Los filtros se cruzan entre sí y todo se actualiza a la vez.
- **Explorar el mapa** en plano o en globo, como puntos o como densidad. El color indica la profundidad (naranja, verde azulado y violeta) y el tamaño, la magnitud.
- **Reproducir el año** y ver aparecer los terremotos día a día.
- **Leer las respuestas** sin buscarlas: cinco indicadores, un resumen en lenguaje natural y gráficas cuyo título cuenta la conclusión: línea para la evolución, histograma de magnitudes (con una pestaña de profundidad), barras ordenadas para las zonas y mapa para las ubicaciones.
- **Usarlo en el móvil**, con los filtros en un cajón y el mapa preparado para gestos táctiles.

| Al filtrar por país, el mapa se encuadra solo | Vista de globo |
|:---:|:---:|
| ![Dashboard filtrado por Japón, con el mapa encuadrado en el país](docs/img/filtro-pais.png) | ![Dashboard con el mapa en forma de globo](docs/img/globo.png) |

<p align="center"><img src="docs/img/movil.png" width="280" alt="Dashboard en un móvil, con el mapa y los filtros en un cajón"></p>

## Cómo funciona

```mermaid
flowchart LR
    A[USGS y EMSC] --> B[(PostgreSQL<br/>Observatorio Sísmico)]
    B --> C[Cuaderno Jupyter<br/>SQL · limpieza · KPIs]
    C --> D[Un único HTML<br/>con los datos dentro]
    D --> E[Netlify]
```

El cuaderno se ejecuta igual en el equipo local y en una instancia EC2 de AWS, con el mismo resultado. Los filtros, el mapa y las gráficas se calculan en el navegador.

| Capa | Tecnologías |
|---|---|
| Datos | PostgreSQL 17, SQL |
| Análisis | Python, pandas, psycopg2, Jupyter |
| Visualización | HTML, CSS y JavaScript, Plotly.js, d3-geo, canvas |
| Infraestructura | Docker Compose, AWS EC2 (Ubuntu), SSH, scripts Bash |
| Publicación | Netlify (sitio estático) |

**Índice:** [Arquitectura](#arquitectura) · [Fases del proyecto](#fases-del-proyecto) · [Puesta en marcha](#puesta-en-marcha) · [Servidor de AWS](#servidor-de-aws-retomar-y-apagar) · [Estructura](#estructura) · [Origen de los datos](#origen-de-los-datos)

## Arquitectura

En local:

```text
Cursor / navegador ── localhost:8888 ──► Jupyter (contenedor) ── red Docker ──► postgres:5432
```

En AWS, sin exponer ningún servicio a Internet (solo el puerto 22, solo desde una IP):

```text
Equipo local                                         EC2 (Ubuntu 24.04)
────────────                                         ──────────────────
Navegador ─► 127.0.0.1:18888 ┐                      Docker Compose
Cliente SQL ► 127.0.0.1:15432 ┴─ túnel SSH cifrado ─►  ├─ Jupyter     127.0.0.1:8888
VS Code (Remote - SSH) ──────── conexión SSH ───────►  └─ PostgreSQL  127.0.0.1:5432
                                 (puerto 22)
```

## Fases del proyecto

Objetivo: analizar los terremotos del Observatorio con Python y un dashboard interactivo, primero en local y después sobre una instancia en AWS, accediendo de forma remota y segura. El orden sigue lo planteado en clase: primero Jupyter en Docker conectado a la base de datos, después la infraestructura en AWS con un bastión.

| Fase | Objetivo | Entregable | Estado |
|---|---|---|---|
| 1 | Infraestructura local | Jupyter en Docker conectado a PostgreSQL y usado desde el editor (Cursor) | Completada |
| 2 | Análisis y dashboard | Cuaderno con extracción, limpieza y KPIs, y dashboard interactivo exportable a HTML | Completada |
| 3 | AWS: instancia y acceso seguro | EC2 creada con grupo de seguridad cerrado (solo SSH desde mi IP), par de claves, huella del servidor verificada y primera conexión SSH | Completada |
| 4 | AWS: servicios y datos | Docker, PostgreSQL con `historico` y `geo` cargados, usuario de solo lectura y Jupyter, sin puertos abiertos a Internet | Completada |
| 5 | Trabajo remoto | Túneles a 5432 y 8888, editor conectado por SSH y cuaderno de la fase 2 ejecutado contra la base de AWS | Completada |
| 6 | Automatización, rediseño del dashboard y publicación | Script Bash que verifica la huella y abre los túneles, dashboard rediseñado y publicado en Netlify. VPN y generación de la clave en el script: pendientes de confirmar | Completada (extras opcionales pendientes) |

### Fase 1 · Infraestructura local
Jupyter en un contenedor Docker, en la misma red que PostgreSQL, y el editor usándolo como kernel. Se verifica con `notebooks/01_pruebas_conexion.ipynb`.

### Fase 2 · Análisis y dashboard
`notebooks/dashboard_sismico.ipynb`: SQL con `psycopg2` → DataFrame → calidad y limpieza → agregados y KPIs → plantilla HTML (Plotly.js) → HTML. Se trabaja con el histórico de 2025. El cuaderno define el objetivo y la audiencia, extrae solo las columnas necesarias (con las coordenadas sacadas del JSON original y un `LEFT JOIN` con `geo.pais`, que aquí hace el papel de `reference.country`), revisa la calidad antes de limpiar, conserva los eventos sin país, crea `mes`, `rango_magnitud` y `rango_profundidad`, prepara una tabla agregada por visualización y termina con cinco conclusiones. La plantilla `notebooks/dashboard_plantilla.html` aporta el diseño y el código de las gráficas. El dashboard sigue los principios de diseño de Stephen Few: cabe en una sola pantalla (sin scroll en 1280×720 o más), tema oscuro con la paleta de la web del Observatorio, un solo color de énfasis y casi solo se mueve lo que informa (la excepción es el globo, que gira despacio cuando no se está usando; con «reducir movimiento» no hay animaciones).

- **Panel lateral de filtros** con barras que muestran el peso de cada opción: magnitud mínima, franjas de profundidad, mes y país (con buscador). Se aplican a todo a la vez y se cruzan entre sí. «Restablecer filtros» está arriba e indica cuántos hay activos.
- **Cinco indicadores**, cada uno comparado con la media mensual o con un umbral, con una minigráfica mensual y, con filtros activos, su variación: eventos, magnitud máxima, M ≥ 5, profundidad mediana y grandes terremotos (M ≥ 7). Debajo, un **resumen automático** con los datos filtrados.
- **Mapa propio dibujado en canvas** (plano Natural Earth o globo): el color es la profundidad (naranja, verde azulado y violeta, paleta validada para daltonismo) y el tamaño, la magnitud. Capa opcional de densidad (celdas hexagonales). **Al filtrar por país, mes, magnitud o profundidad se encuadra solo en la zona donde caen los eventos**; al pulsar un terremoto o una zona se acerca y se destaca, con una ficha del evento.
- **Reproducción temporal:** un botón ▶ recorre el periodo y el mapa va mostrando los terremotos día a día, con una marca sobre la gráfica de actividad y velocidades ×1, ×2 y ×4.
- **Gráficas**, cada una con un título que cuenta el mensaje y una línea que explica qué se ve: mayores terremotos, evolución por día o semana en líneas (arrastrar o tocar filtra un periodo), histograma de magnitudes (con una pestaña de magnitud frente a profundidad) y zonas más activas (cuadrículas de 8° con su entorno, incluidas las del mar; pulsar una acerca el mapa).
- **Panel «Acerca de»**, desde el logo y el nombre de la autoría: qué es, de dónde vienen los datos, sus límites, el cuaderno, la página de arquitectura y los enlaces a este repositorio, al Observatorio y al GitHub.
- **Móvil y táctil:** la página se apila, los filtros pasan a un cajón, el mapa admite pellizco con dos dedos (y un botón ✋ para moverlo con un dedo sin atrapar el scroll) y las gráficas no bloquean el desplazamiento.

Los filtros se resuelven en el navegador: el HTML es un único archivo que se abre sin Jupyter ni base de datos.

### Fase 3 · AWS: instancia y acceso seguro
Se hizo desde la consola web de AWS (Learner Lab de AWS Academy, región us-east-1), sin código.
- Una sola EC2 hace de bastión de red y aloja los servicios (más simple y barata que dos instancias): `t3.small`, Ubuntu Server 24.04 LTS, disco de 20 GiB gp3.
- Grupo de seguridad cerrado: solo el puerto 22 (SSH) y solo desde mi IP. Los puertos 5432 y 8888 no se abren.
- Par de claves RSA creado en la consola: la privada (`.pem`) se queda en el equipo local con permisos restringidos y nunca se sube al repositorio; la pública la instala AWS en el servidor.
- **Huella digital** del servidor comprobada antes de confiar en él: la ED25519 del registro del sistema de la instancia coincide con la que muestra SSH en la primera conexión.
- La IP pública cambia cada vez que se detiene y se arranca la instancia.

### Fase 4 · AWS: servicios y datos
- Instalar Docker, clonar el repositorio (entonces privado, con una *deploy key* de solo lectura) y levantar `compose.aws.yaml` con PostgreSQL (5432) y Jupyter (8888), escuchando solo en local. Es un compose autónomo: no depende de la red del Observatorio.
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
- **Script `scripts/conectar.sh`** (hecho): valida la IP y la clave, muestra la huella ED25519 del servidor y pide compararla con la de la consola de AWS antes de guardarla en `known_hosts`, y abre los túneles a Jupyter y PostgreSQL. Con `StrictHostKeyChecking=yes`, si la huella cambia después, SSH se niega a conectar. Se ejecuta con Bash (en Windows, Git Bash):

  ```bash
  ./scripts/conectar.sh <IP_PUBLICA> [RUTA_A_LA_CLAVE.pem]
  ```

  La clave también puede indicarse con `OBSERVATORIO_KEY` (por defecto `~/.ssh/observatorio-key.pem`) y los puertos locales con `PUERTO_JUPYTER` y `PUERTO_POSTGRES` (por defecto 18888 y 15432). El script deja los túneles abiertos hasta pulsar `Ctrl+C`. Alternativa sin script: `ssh observatorio-tunel`, con el bloque de `ssh/config.example`.
- **Script `scripts/actualizar-ip.sh`** (hecho): la IP pública cambia cada vez que se arranca la instancia; este script escribe la nueva en `HostName` de los bloques `observatorio-aws` y `observatorio-tunel` de `~/.ssh/config` (con copia de seguridad en `config.bak`):

  ```bash
  ./scripts/actualizar-ip.sh <IP_PUBLICA>
  ```
- Pendiente: generar la clave en local e instalar la pública desde el propio script.
- **VPN: no implementada.** La superficie expuesta ya es mínima (solo el puerto 22, solo desde una IP), y una VPN propia (por ejemplo WireGuard en la propia instancia) seguiría necesitando un puerto abierto a Internet, el de la VPN, a cambio de más configuración y del riesgo de perder el acceso si falla. Queda como mejora futura: abrir solo el puerto UDP de WireGuard en el grupo de seguridad y entrar por SSH a la IP privada de la VPN.
- **Publicación en Netlify** (hecha): el sitio **https://dashboard-sismico.netlify.app/** es una página estática con cuatro archivos y una carpeta de imágenes: `index.html` (el dashboard, copia renombrada de `notebooks/dashboard_sismico_historico.html`), `cuaderno.html` (el cuaderno ejecutado, con su código y sus resultados) `arquitectura.html` (cómo está montado el proyecto: esquema, seguridad por capas, incidencias y comprobaciones; su fuente es `docs/arquitectura.html`) y `metabase.html` (la versión del análisis hecha con Metabase y el agente de IA con MCP, con sus capturas en la carpeta `img/`; su fuente es `docs/metabase.html` y las imágenes `docs/img/metabase-*.webp` y `docs/img/mcp-*.webp`). Desde la cabecera del dashboard hay dos botones, «Cuaderno Jupyter» y «Cómo está montado» (solo con el icono en pantallas estrechas), y las mismas dos tarjetas-botón en el panel «Acerca de» (se abre pulsando el logo y el nombre de la autoría), junto a los enlaces a este repositorio, al del Observatorio y al GitHub de la autoría; las páginas secundarias llevan una barra con «← Volver al dashboard». En la web los enlaces son relativos y, si se abre el HTML suelto en local, apuntan a la versión publicada. El título de la pestaña es «Dashboard Sísmico 2025» y el favicon (una onda sísmica cian) va incrustado en el propio HTML. No hace falta tener encendido Docker ni AWS para verlo. Para actualizarlo: volver a ejecutar el cuaderno y exportarlo con `jupyter nbconvert --to html --execute dashboard_sismico.ipynb` dentro del contenedor (el `.ipynb` del repositorio se guarda sin salidas a propósito), copiar los HTML a una carpeta como `index.html`, `cuaderno.html`, `arquitectura.html` y `metabase.html`, con las imágenes de `docs/img/` en una subcarpeta `img/`, y arrastrarla a la sección *Deploys* de ese sitio.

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

## Servidor de AWS: retomar y apagar
**Retomar** (la instancia está detenida):
1. En AWS Academy, *Start Lab* y esperar al círculo verde; abrir la consola.
2. EC2 → Instancias → *Iniciar instancia*. Esperar a *En ejecución* y copiar la IP pública nueva. Los contenedores arrancan solos (`restart: unless-stopped`).
3. Actualizar el atajo SSH con la IP nueva (necesario para el editor remoto):

   ```bash
   ./scripts/actualizar-ip.sh <IP_PUBLICA>
   ```
4. Abrir los túneles y dejar esa terminal abierta:

   ```bash
   ./scripts/conectar.sh <IP_PUBLICA>
   ```

   Si la IP es nueva, el script muestra la huella del servidor: compararla con la del registro del sistema de la instancia (*Acciones → Supervisar y solucionar problemas → Obtener registro del sistema*, línea ED25519) antes de confirmar.
5. Jupyter queda en `http://127.0.0.1:18888/?token=<JUPYTER_TOKEN>` (el token está en el `.env` del servidor) y PostgreSQL en `127.0.0.1:15432`. Para el editor remoto: `ssh observatorio-aws`.

**Si cambia `requirements.txt`** (como al añadir `psycopg2`), en el servidor hay que traer el código y reconstruir la imagen antes de ejecutar el cuaderno:

```bash
git pull
docker compose -f compose.aws.yaml up -d --build
```

**Apagar:** cerrar los túneles con `Ctrl+C`, cerrar las sesiones del servidor y detener la instancia (*Estado de la instancia → Detener instancia*; nunca *Terminar*, que borra la instancia y su disco).

## Estructura
| Ruta | Contenido |
|---|---|
| `Dockerfile`, `requirements.txt` | Imagen de Jupyter (fijada por digest) con `psycopg2`, `psycopg` (pruebas de conexión) y `plotly` en versión fija |
| `compose.yaml` | Servicio `jupyter`, publicado solo en `127.0.0.1:8888`, unido a la red externa del Observatorio |
| `compose.aws.yaml` | Despliegue autónomo para el servidor de AWS: PostgreSQL 17 con volumen propio y Jupyter, ambos solo en `127.0.0.1`. Uso: `docker compose -f compose.aws.yaml up -d --build` |
| `notebooks/01_pruebas_conexion.ipynb` | Pruebas de conexión y exploración de esquemas |
| `notebooks/dashboard_sismico.ipynb` | EDA, limpieza, KPIs, generación del dashboard y exportación |
| `notebooks/dashboard_plantilla.html` | Plantilla del dashboard (diseño, estilos y gráficas); el cuaderno le inserta los datos |
| `notebooks/dashboard_sismico_historico.html` | Dashboard exportado con el histórico de 2025: un único archivo con los datos y el logo dentro (necesita internet para cargar Plotly.js, d3-geo, topojson y el mapa base desde CDN). Es el que se publica en Netlify. La versión `_live` se genera al ejecutar con `ORIGEN = "live"` y no se versiona |
| `docs/img/` | GIF y capturas del dashboard que usa este README |
| `docs/metabase.html` | Página «Versión con Metabase»: el dashboard de Metabase y el agente de IA con MCP, con capturas (`docs/img/metabase-*.webp`, `docs/img/mcp-*.webp`); se publica junto al dashboard |
| `docs/arquitectura.html` | Página «Cómo está montado» (esquema SVG, seguridad por capas, fases, incidencias y comprobaciones); se publica junto al dashboard en Netlify |
| `scripts/conectar.sh` | Script Bash que comprueba la huella del servidor y abre los túneles a Jupyter (18888) y PostgreSQL (15432) |
| `scripts/actualizar-ip.sh` | Script Bash que escribe la IP pública nueva de la instancia en `~/.ssh/config` |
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
