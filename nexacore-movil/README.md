# NexaCore · App móvil del administrador (Flutter)

App Android de uso exclusivo del **administrador**: productos e inventario, compras, ventas / pedidos y dashboard. Sigue la matriz `Matriz_Movil_NexaCore_corregida.xlsx` y usa **la misma API que la web** (`../nexacore-api`), así que los pedidos de la tienda virtual, el stock y los estados se ven igual en los dos canales.

## Conexión con la API
- Por defecto apunta a Render: `https://nexacore-qllh.onrender.com`.
- Para otra API, compila con `--dart-define=API_URL=http://10.0.2.2:4000` (10.0.2.2 es el PC visto desde el emulador de Android).
- El plan gratuito de Render "duerme" el servidor: el primer ingreso puede tardar cerca de un minuto.
- Tras iniciar sesión la app lee las tablas con `GET /api/estado` y cada 5 s revisa cambios (RNF-016). Cada acción llama al endpoint REST de la API y vuelve a cargar los datos.

**Acceso:** usuario `admin@nexacore.co`.
- En **Render**, la contraseña es la de la variable `ADMIN_PASSWORD` del servicio (*Environment*). Se fijó al crear el Blueprint y no está en el repositorio.
- En una instalación local es `ADMIN_PASSWORD` del `.env` de la API, o `Admin2026*` si no se definió.
- Si no se conoce, usa *¿Olvidaste tu contraseña?*. Sin SMTP configurado, el código aparece en *Logs* de Render.

Las cuentas que no son Administrador no pueden entrar, por ejemplo `carlos@nexacore.co` con rol Vendedor.

## Generar el APK (Windows)
Gradle no compila en rutas con tildes o espacios, como `C:\Users\Nombre Apellido\...`, así que se compila desde una copia en `C:\dev`:
```powershell
robocopy . C:\dev\nexacore-movil-build /MIR /XD build .dart_tool windows linux macos web .idea
cd C:\dev\nexacore-movil-build
flutter build apk --release
```
El APK queda en `C:\dev\nexacore-movil-build\build\app\outputs\flutter-apk\app-release.apk`.

## Estructura
- `lib/core/api.dart`: cliente HTTP (token JWT, errores en español y subida de archivos).
- `lib/core/store.dart`: estado de la app. Convierte `/api/estado` en modelos, contiene las operaciones y los indicadores del dashboard.
- `lib/core/models.dart`: Producto, Compra, Venta, Línea, Cliente, Historial…
- `lib/core/notificaciones.dart`: aviso de pedidos nuevos de la tienda virtual (CA_M34_04).
- `lib/screens/`: auth, shell, dashboard, reportes, productos, inventario (recepción e inventario ciego), compras, ventas, forms y pickers. Los pickers incluyen escáner, cámara, comprobantes e impresión Bluetooth.

## Cómo funciona cada flujo
| Flujo | Implementación |
|---|---|
| Login / bloqueo | `POST /auth/login`. Tras 5 intentos fallidos el acceso se bloquea 15 min. Se cierra la sesión tras 30 min de inactividad. |
| Recuperar clave | `POST /auth/recuperar` envía un código de 6 dígitos al correo, válido 30 min (requiere SMTP en la API; sin SMTP el código queda en el registro del servidor). |
| Perfil | `PUT /auth/perfil` |
| Productos | Crear o editar con foto (cámara o galería). Cambiar las existencias genera un movimiento de **Ajuste** en el kardex. |
| Escáner | `mobile_scanner` con la cámara. Si no hay permiso se digita el código. |
| Compras | Se arma un borrador en el teléfono. Al **formalizar** pasa a `Pendiente`, luego a `En tránsito` y finalmente se recepciona (el stock entra al recibirla). Anular exige motivo. |
| Recepción | Cuenta lo recibido escaneando. Si hay diferencias, la novedad es obligatoria. |
| Inventario ciego | `POST /productos/inventario-ciego` |
| Ventas POS | Se arma en el teléfono. Al cobrar se registra el pedido con origen "App móvil", se descuenta el stock y se sube el comprobante. La pasarela PSE / Nequi / tarjeta es **simulada**: la tarjeta se rechaza en el primer intento para mostrar el rechazo. |
| Pedidos web | Llegan solos con notificación. *Aprobar* los pasa a `Aprobada`. *Rechazar* los cancela con motivo y devuelve el stock. |
| Estados | Pendiente → Aprobada → En proceso → Finalizada. También Cancelada, con motivo y devolución de stock. Se guarda el historial con fecha y responsable. |
| Comprobante | JPG, PNG o PDF de máximo 5 MB, tomado con la cámara o elegido como archivo. Se ve en la app o se comparte. |
| Impresión | Impresora térmica Bluetooth emparejada (ESC/POS, 58/80 mm), con `print_bluetooth_thermal`. |
| Reportes | Se comparten o guardan como CSV, que abre Excel (`share_plus`). |

## Pruebas
```powershell
flutter test
```
