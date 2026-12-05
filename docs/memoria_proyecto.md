# Memoria del proyecto: Dashboard Sísmico

## 1. Resumen

Dashboard Sísmico es un entorno de análisis y visualización de terremotos. Un contenedor Jupyter lee la base de datos PostgreSQL del Observatorio Sísmico (proyecto aparte que recoge eventos de USGS y EMSC) y genera un dashboard interactivo (filtros, mapa plano o globo, indicadores y gráficas) en un único HTML que cabe en una pantalla y también funciona en móvil. El trabajo se desarrolló primero en local y después se desplegó en una instancia de AWS, a la que se accede de forma remota y segura mediante SSH, sin exponer ningún servicio a Internet. El HTML resultante está publicado como página estática en Netlify (https://dashboard-sismico.netlify.app/).

**Resultado:** el mismo cuaderno de análisis se ejecuta contra la base local y contra la base alojada en AWS, con idénticos resultados (18.302 eventos del catálogo de 2025).

| Fase | Contenido | Estado |
|---|---|---|
| 1 | Infraestructura local: Jupyter en Docker conectado a PostgreSQL | Completada |
| 2 | Análisis de datos y dashboard interactivo | Completada |
| 3 | AWS: instancia EC2 y acceso SSH seguro | Completada |
| 4 | AWS: Docker, PostgreSQL con datos y Jupyter | Completada |
| 5 | Trabajo remoto: túneles SSH y editor remoto | Completada |
| 6 | Automatización (scripts Bash), documentación, rediseño del dashboard y publicación en Netlify | Completada (VPN y generación de la clave en el script, pendientes de confirmar con el profesor) |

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
- `Dockerfile`: imagen oficial `quay.io/jupyter/datascience-notebook` fijada por *digest*, con las dependencias de `requirements.txt` (`psycopg2-binary`, `psycopg[binary]` y `plotly`, en versión exacta).
- `compose.yaml`: servicio `jupyter` publicado solo en `127.0.0.1:8888` y unido a la red Docker externa del Observatorio, de modo que alcanza la base por el nombre de host `postgres`.
- Credenciales y token de Jupyter en un `.env` no versionado; `.env.example` documenta las variables. El token es fijo para que la configuración del editor sobreviva a la recreación del contenedor.
- `notebooks/01_pruebas_conexion.ipynb`: comprobación de la conexión, esquemas y recuentos.

**Verificación.** Configuración válida, recreación del entorno desde cero correcta, el servidor rechaza peticiones sin token (403) y las acepta con él (200), y el cuaderno de pruebas se ejecuta sin errores.

## 4. Fase 2 · Análisis y dashboard

**Objetivo.** Un cuaderno que extraiga, valide y analice los datos y produzca un dashboard interactivo exportable.

**Objetivo y audiencia del cuadro de mando.** Responder de un vistazo dónde, cuándo, con qué fuerza y a qué profundidad hubo terremotos en 2025, para divulgación (público general, estudiantes y docentes).

**Flujo:** PostgreSQL → SQL (`psycopg2`) → DataFrame → calidad y limpieza → agregados y KPIs → plantilla HTML (Plotly.js) → HTML.

**Implementación** (`notebooks/dashboard_sismico.ipynb`)
- Extracción con `ORIGEN` configurable: `historico` (catálogo USGS de 2025, magnitud ≥ 4, 18.302 eventos) o `live` (flujo USGS + EMSC en tiempo real, excluyendo eventos retirados). Los orígenes no se mezclan porque pueden contener el mismo terremoto con identificadores distintos.
- Conexión con `psycopg2`, sesión de solo lectura y credenciales en variables de entorno. La consulta pide solo las columnas usadas, extrae longitud y latitud del JSON original (`raw → geometry → coordinates`) y cruza con `geo.pais` mediante `LEFT JOIN`. En esta base, `geo.pais` hace el papel de `reference.country`.
- Calidad antes de limpiar: tipos, nulos, duplicados y rangos. Los eventos sin país se conservan sin inventarles uno: eliminarlos falsearía los resultados.
- Variables derivadas (`mes`, `rango_magnitud`, `rango_profundidad`), validaciones y una tabla agregada por visualización.
- Cinco KPIs en el cuaderno, con la misma referencia que en el dashboard (media mensual o umbral).
- Dashboard interactivo generado a partir de una plantilla HTML (`notebooks/dashboard_plantilla.html`) a la que el cuaderno inserta los datos ya limpios. Tema oscuro con la paleta de la web del Observatorio. Un criterio de diseño guía todo (principios de Stephen Few): cabe en una sola pantalla, sin decoración que no informe, un solo color de énfasis y gris para el contexto. Casi solo se mueve lo que informa (parpadeo al cambiar un valor, anillos sobre los terremotos de M ≥ 7); la excepción es el globo, que gira despacio cuando no se está usando. Todo se desactiva con la preferencia «reducir movimiento».
- Panel lateral de filtros con barras que muestran el peso de cada opción: magnitud mínima, franjas de profundidad, mes y país (con buscador). Se aplican a todo a la vez y se cruzan entre sí. El botón «Restablecer filtros» está arriba y muestra cuántos hay activos.
- Cinco indicadores, cada uno comparado con la media mensual o con un umbral, con una minigráfica mensual y, con filtros activos, su variación: eventos, magnitud máxima, eventos de M ≥ 5, profundidad mediana y grandes terremotos (M ≥ 7). Debajo, un resumen automático en una o dos frases con los datos filtrados.
- Mapa propio dibujado en canvas (plano Natural Earth o globo) con el **color = profundidad** (naranja, verde azulado y violeta, paleta validada para daltonismo) y el **tamaño = magnitud**, capa opcional de densidad (celdas hexagonales), zoom, arrastre, ficha del terremoto y reproducción temporal del periodo. **Al filtrar por país, mes, magnitud o profundidad, el mapa se encuadra solo en la zona donde caen los eventos**, tanto en el plano como en el globo. Al pulsar un terremoto o una zona se acerca y se destaca.
- Gráficas, cada una con un título que cuenta el mensaje y una línea que explica qué se ve: mayores terremotos; evolución por día o semana en líneas (con los M ≥ 7 marcados y la mediana; arrastrar o tocar filtra un periodo); histograma de magnitudes, con una pestaña de magnitud frente a profundidad; y zonas más activas (cuadrículas de 8° con su entorno, incluidas las del mar, que el filtro de país no cubre).
- Un panel «Acerca de» (se abre pulsando el logo y el nombre de la autoría) con qué es el dashboard, de dónde vienen los datos, sus límites, el cuaderno, la página de arquitectura y los enlaces a este repositorio, al del Observatorio y al GitHub de la autoría. El logo va incrustado: el HTML sigue siendo un único archivo.
- **Móvil y táctil:** la página se apila, los filtros pasan a un cajón, el mapa admite pellizco con dos dedos y un modo «mover con un dedo» para no atrapar el scroll, y las gráficas no bloquean el desplazamiento.
- Cinco conclusiones para divulgación, con las cifras calculadas a partir de los datos.
- Decisiones de diseño: lectura en Z (indicadores arriba, mapa en el centro, detalle abajo); línea para el tiempo, histograma para la distribución, barras ordenadas para las zonas y mapa para las ubicaciones. El filtro geográfico es por país: no se agrupa el mar en una sola categoría, porque reuniría cosas muy distintas; se explora en el mapa y en las zonas. El globo es una vista opcional.
- Exportación a `notebooks/dashboard_sismico_historico.html`, un único archivo (≈ 1,4 MB) que lleva los datos y el logo dentro y carga Plotly.js, d3-geo, topojson y el mapa base desde CDN.

**Resultados del histórico 2025:** 18.302 eventos; magnitud máxima 8,8 (península de Kamchatka, 29/07/2025) y media 4,51; 2.129 eventos de magnitud ≥ 5; profundidad media 72,4 km y mediana 20,9 km; 87 países identificados; mes de mayor actividad: julio, por las réplicas del terremoto de Kamchatka.

**Limitaciones de los datos**
- El histórico es un catálogo de magnitud ≥ 4, no completo.
- Solo el 21,6 % de los eventos tiene país asignado (el resto cae en el mar o fuera de los polígonos usados): el filtro de país solo cubre ese subconjunto. Por eso las «zonas más activas» se calculan con todos los eventos.
- Conviven tipos de magnitud (`mb`, `mww`, `ml`…) no estrictamente comparables.
- Las fechas están en UTC y el HTML exportado es una instantánea que no se actualiza solo.

**Verificación del dashboard**
- Tras los últimos ajustes: cuaderno ejecutado de principio a fin sin errores en local; 1440×900 y 1280×720 sin scroll; móvil 375×812 sin desbordes; sin errores en la consola. Las coordenadas extraídas del JSON coinciden con las columnas en los 18.302 eventos.
- Las pruebas siguientes son de la versión anterior del diseño:
- Se probó en el navegador a 1440×900 y 1280×760 (sin scroll), en móvil 375×812, apaisado 812×375 y tableta 768×1024 (sin desbordes horizontales y sin errores en la consola).
- **Rendimiento del mapa:** al arrastrar con los 18.302 puntos, la mediana por fotograma bajó de unos 52 ms a unos 15 ms en el plano y de 22 ms a unos 10 ms en el globo. Mientras se arrastra el plano se dibujan menos puntos pequeños; siguen siendo círculos y al soltar vuelve la imagen completa.
- **Daltonismo:** las tres franjas de profundidad se pasaron por un validador de paletas categóricas (separación para visión normal y para daltónicos, contraste con el fondo). La paleta anterior (cian, azul y violeta) no lo superaba.
- El HTML oficial coincide con la plantilla más los datos del cuaderno (comprobado: mismos 18.302 eventos y mismo contenido salvo la fecha de generación).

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

**Verificación.** `dashboard_sismico.ipynb` se ejecuta de principio a fin en AWS, tanto desde el navegador (por el túnel) como desde VS Code, y obtiene los mismos 18.302 eventos que en local. Esta comprobación es anterior al paso a `psycopg2`: para repetirla hay que actualizar el código y reconstruir la imagen en el servidor.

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
| `docs/` | Esta memoria y la página «Cómo está montado» (`arquitectura.html`) |
| `sql/` | Scripts del usuario de solo lectura (local y AWS) |
| `ssh/config.example` | Plantilla de configuración SSH y túneles |
| `scripts/conectar.sh` | Script Bash que verifica la huella del servidor y abre los túneles |
| `scripts/actualizar-ip.sh` | Script Bash que escribe la IP pública nueva de la instancia en `~/.ssh/config` |
| `.env.example` | Variables de entorno necesarias, sin valores |

## 11. Fase 6 · Automatización y rediseño del dashboard

**Hecho.** `scripts/conectar.sh` valida la IP y la clave, muestra la huella ED25519 del servidor y exige confirmarla contra la de la consola de AWS antes de guardarla en `known_hosts`, y abre los túneles a Jupyter (18888) y PostgreSQL (15432). Con `StrictHostKeyChecking=yes`, un cambio posterior de huella hace que SSH rechace la conexión. El bloque `observatorio-tunel` de `ssh/config.example` ofrece la misma funcionalidad sin script y se ha probado. Ambos se verificaron comprobando que los dos puertos locales aceptan conexiones.

**Hecho (IP).** `scripts/actualizar-ip.sh` escribe la IP pública nueva en los bloques `observatorio-aws` y `observatorio-tunel` de `~/.ssh/config`, con copia de seguridad, porque la IP cambia en cada arranque de la instancia. El flujo para retomar el trabajo (iniciar la instancia, actualizar la IP, abrir los túneles) y para apagarlo está documentado en el README.

**Hecho (dashboard).** Se rehízo en una plantilla HTML de una sola pantalla (ver fase 2) y se refinó con los principios de diseño de dashboards de Stephen Few: mapa con color por profundidad y encuadre automático al filtrar, indicadores con contexto, gráficas con título-mensaje y explicación, zonas más activas, panel «Acerca de» con la autoría y adaptación a móvil.

**Hecho (publicación).** El HTML se publicó como página estática en Netlify, en un sitio propio (https://dashboard-sismico.netlify.app/), con tres archivos: `index.html` (el dashboard), `cuaderno.html` (el cuaderno ejecutado exportado a HTML, con su código y sus resultados y sin credenciales) y `arquitectura.html` (una página que explica cómo está montado el proyecto, con un esquema, la seguridad por capas, las incidencias y las comprobaciones). Desde la cabecera del dashboard hay dos botones hacia el cuaderno y la arquitectura, y las mismas dos tarjetas-botón destacadas en el panel «Acerca de», junto a enlaces al repositorio de este proyecto, al del Observatorio y al GitHub de la autoría, de modo que basta una sola URL para ver el resultado, cómo se obtuvo y cómo está montado. La pestaña se titula «Dashboard Sísmico 2025» y lleva un favicon propio incrustado. No hace falta tener nada encendido (ni Docker ni AWS) para verlo. Para actualizarlo: volver a ejecutar el cuaderno, exportarlo a HTML y arrastrar la carpeta con los tres archivos a la sección *Deploys* de ese sitio.

**Pendiente (opcional, a la espera de confirmar el alcance).**

- Generar la clave en local e instalar la pública desde el propio script.
- **VPN: no implementada.** La superficie expuesta ya es mínima (solo el puerto 22, solo desde una IP) y una VPN propia (por ejemplo WireGuard en la propia instancia) seguiría necesitando un puerto abierto a Internet, el de la VPN, a cambio de más configuración y del riesgo de perder el acceso si falla. Queda como mejora futura: abrir solo el puerto UDP de WireGuard en el grupo de seguridad y entrar por SSH a la IP privada de la VPN.
- Mejoras posibles: IP elástica y una instancia con más memoria.

## 12. Conclusiones

El proyecto demuestra un flujo completo: del análisis local con Docker al despliegue en la nube con acceso remoto restringido. Las decisiones clave fueron cerrar todos los puertos salvo SSH, tunelizar los servicios internos, aplicar mínimo privilegio en base de datos y repositorio, y verificar cada fase con comprobaciones objetivas (recuentos idénticos, escritura rechazada, puertos solo en loopback). El resultado visible es un dashboard publicado y consultable sin infraestructura encendida, diseñado con criterios explícitos de visualización (claridad, un solo color de énfasis, color validado para daltonismo) y usable también en móvil.
