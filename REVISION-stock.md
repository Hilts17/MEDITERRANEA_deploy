# Revisión de la aplicación `stock` de MEDITERRÁNEA

Fecha: 19/12/2026. Revisión del código de `Hilts17/MEDITERRANEA_stock` (rama `main`, commit `e5752cf`), antes de instalarla en el servidor. Mismo patrón que las revisiones de Ginecenter, Belladona, y de historias e intervenciones (`REVISION.md`): cada punto se ha comprobado en este código.

**Qué se ha hecho:** leer el código, instalar las dependencias en local (`composer install`), `composer audit` y la batería completa de tests: **521 tests, todos bien** (14 incompletos: las dos rutas que los tests excluyen a propósito, `download/{id}` y `getFileInfo`). No hay base de datos local ni se ha abierto la app en el navegador.

Comprobación: **[C]** = leído en el código · **[T]** = comprobado con los tests o ejecutando código · **[S]** = hay que mirarlo en el servidor.

## 1. Mapa

App de almacén nueva, hecha por Hilts17 del 10 al 17/12/2026. **Parte de una copia de `GINECENTER_citas` de hacia el 02/12**: la versión de Hilts17 anterior a la revisión de Ginecenter (los commits de Alfonso del 04/12 en adelante no están). Se quitó la parte clínica y se añadió lo propio de stock.

| Parte | Qué es | Estado |
|---|---|---|
| **Heredada de Ginecenter citas** | Login (con límite de intentos), usuarios, roles y permisos (spatie), configuración, subida y descarga de archivos, auditoría, papelera y purga, plantillas y `gyasys.js` | **Sin las correcciones de la revisión de Ginecenter.** De ahí salen casi todos los hallazgos de seguridad |
| **Propia de stock** | Almacenes, categorías, proveedores y productos (`CatalogoController` y los que heredan de él); lotes, existencias y movimientos (`App\Stock\Stock`, `StockController`); lector de códigos (DataMatrix, GS1-128, EAN-13) y etiquetas Code 128 (`App\Stock\Codigos`, `CodigosController`); importador del inventario inicial desde Excel (`stock:importar-inventario`) | Bien planteada (ver sección 3) |

- Estructura de 5.5, como las otras: la raíz del repositorio es la carpeta pública y la app está en `_laravel/`.
- Base de datos nueva: 6 migraciones de creación de tablas y `DatabaseSeeder` con permisos, 4 roles (Administración, Responsable de almacén, Personal sanitario, Solo consulta), ajustes y 2 almacenes. **No crea usuarios.**
- No adjunta archivos a ninguna ficha: la subida solo se usa para el avatar del usuario.

## 2. Hallazgos

### A. Seguridad

| # | Hallazgo | Comp. |
|---|---|---|
| S1 | **`.git`, `.env` y ficheros ocultos accesibles por HTTP.** El `.htaccess` de la raíz era el anterior a la revisión, y el despliegue clona el repositorio dentro de la carpeta que publica Apache: `/stock/.git/config` se habría podido descargar. Tampoco desactivaba los listados de carpetas ni bloqueaba `storage/files`. El de `_laravel` usaba la sintaxis de Apache 2.2 y dejaba pasar a `127.0.0.1`.<br>**CORREGIDO 19/12 (commit `e5752cf`, subido):** los dos `.htaccess` de historias, idénticos. | [C] |
| S2 | **La subida de archivos no valida nada en el servidor.** `FilesController@upload` toma `name` y `model` del navegador: la extensión sale del nombre (se puede subir un `.php`) y `name`/`model` admiten `../`, así que se puede escribir fuera de la carpeta. Requiere `general.uploadFile`, que tienen Administración y Responsable de almacén. Desde S1 un fichero subido ya no se ejecuta ni se sirve, pero sí se puede subir.<br>**En Ginecenter:** S2 (commit `2293486`) y el arreglo de la subida de S9 (`e923c8d`). Historias e intervenciones lo tienen corregido.<br>**CORREGIDO 19/12 (commit `851df43`):** `FilesController` es el de historias, salvo dos cosas: la lista de fichas con archivos está vacía (stock no adjunta nada, así que solo se admite la imagen de perfil) y `updateSort` se queda como estaba (menor aparte). Comprueba tipo, ficha, id, nombre y extensión antes de escribir nada; el nombre temporal lo pone el servidor; lo que se sube como imagen tiene que ser JPG o PNG; solo se cambia la imagen de otro usuario con `users.update`; y no acepta un archivo que no haya llegado en la petición (CVE de S9). La imagen de perfil se devuelve como ruta relativa, que `users.js` ya completa con la dirección de la app. `users.js` avisa si el servidor rechaza la imagen. Test nuevo `SubidaDeArchivosTest` (9 pruebas; con el controlador anterior fallan 7). | [T] |
| S3 | **Se puede cambiar la contraseña del super_admin** con `users.update`: `CheckSecureId` no actúa si no se envía `secureId`. El controlador toma el `id` del formulario, no de la URL. Borrar usuarios no protege ni al super_admin ni a uno mismo. Lo mismo en roles.<br>**En Ginecenter:** S4 (`b3de725`).<br>**CORREGIDO 19/12 (commit `0e1b971`):** como en historias. `CheckSecureId` es regla implícita: se comprueba siempre, y si falta o está manipulado es un error de validación, no un 500 (los tres formularios que la usan, usuarios, «Mi perfil» y roles, ya la enviaban, también al crear). En `UsersController`, quien no es super_admin no puede modificar ni borrar a un super_admin (404, como ya hacía al abrir su ficha), y nadie puede borrarse a sí mismo. No incluye F3 ni F5, que van aparte. Test nuevo `SecureIdYSuperAdminTest` (9 pruebas; con el código anterior fallan 6). | [T] |
| S4 | **Librerías con fallos de seguridad publicados** (`composer audit`, 19/12): **39 avisos en 9 paquetes, 8 de gravedad alta** (Laravel 12.74, Symfony, Guzzle, Carbon). Historias, ya actualizada, tiene 1. Uno de los altos es el de la subida de archivos que en Ginecenter se cerró con S9.<br>**En Ginecenter:** S9 (`e923c8d`), y en historias e intervenciones su S11.<br>**CORREGIDO 19/12 (commit `b8d1e02`):** `composer update`, 31 paquetes, todos dentro de la misma versión mayor (Laravel 12.74.0 → 12.77.0, Symfony 7.4.27, Carbon 3.16.0, Guzzle 7.19.1). Solo cambia `composer.lock`. `composer audit`: sin avisos. Composer acaba con código 100 porque al final no puede autenticarse en GitHub, como en Ginecenter; lo instalado coincide con `composer.lock`. La parte de código del CVE de la subida (`isValid()`) entró con S2. Batería completa: 539 pruebas, todas bien.<br>**Visto de paso:** Guzzle 7.19.1 cierra un aviso nuevo (alto, publicado después del 16/12) que tienen las otras 8 apps con 7.19.0: *proxy request header used as the HTTP proxy on CLI application servers*. Por el título, solo afecta a apps servidas desde la línea de comandos; las nuestras van con Apache y no hacen peticiones HTTP salientes. | [T] |
| S5 | **`api/user` con el guard `token`: error 500 a voluntad, sin sesión.** `?api_token=x` busca la columna `users.api_token`, que no existe. No la usa nada.<br>**En Ginecenter:** D9 (`80d4b30`); en historias e intervenciones, S12.<br>**CORREGIDO 19/12 (commit `cab3f8d`):** como en historias. Fuera `routes/api.php`, `mapApiRoutes` (`RouteServiceProvider`), el guard `api` (`config/auth.php`) y el grupo de middleware `api` (`Kernel`); los tres ficheros son ahora los de historias, con el comentario renumerado a S5. Ningún rol ni permiso usaba ese guard; desaparece solo esa ruta y `api/user` da 404. Test nuevo `SinApiTest`; en `RutasGetComoAdministradorTest` sobra la línea que esperaba `api/user`. | [T] |
| S6 | **Datos sin escapar (`{!! !!}`) en las vistas heredadas:** usuarios, roles, configuración y las plantillas (18 `value="{!!`). Un texto con comillas se corta y permite inyectar código. **Las vistas propias de stock escapan bien.**<br>**En Ginecenter:** S8 (`764317e`, `a929803`, `b21ac93`). | [C] |
| S7 | **Cierre de sesión por GET** (`logout`). Riesgo bajo. **Pendiente también en historias e intervenciones, en Ginecenter y en Belladona**: se hará igual en todas. | [C] |

### B. Funcionalidad

| # | Hallazgo | Comp. |
|---|---|---|
| F1 | **`http://172.26.0.200/stock/` da 404:** no hay ruta para la raíz, solo `/stock/login`. Además, el script de despliegue comprueba justo esa dirección y dirá que la app «no responde bien».<br>**En Ginecenter:** pantalla de entrada (`BienvenidaController`, commit `8e0561c`, D5). Historias e intervenciones la tienen.<br>**CORREGIDO 19/12 (commit `eb6d07c`):** como en historias. Ruta `/` (`bienvenida`): sin sesión, una pantalla con el nombre de la intranet y el botón «Entrar», que lleva al login; con sesión, directamente a la intranet. Se borra `welcome.blade.php`, la bienvenida de ejemplo de Laravel, que no usaba nada (cargaba tipografías de Google), como se hizo en Ginecenter. Test nuevo `PantallaDeBienvenidaTest`, y `GET /` en `RutasGetComoAdministradorTest`. | [T] |
| F2 | **No hay forma de crear el primer usuario.** Ni las migraciones ni `DatabaseSeeder` crean usuarios, `DatosDePruebaSeeder` se niega a ejecutarse en producción y la app no tiene registro. Sin un super_admin nadie puede entrar, ni dar de alta a los demás, ni importar el inventario (el importador pide un usuario).<br>Opciones: un comando `artisan` que cree el super_admin pidiendo nombre, correo y contraseña, o crearlo con `tinker` en el despliegue. **Preguntar a Hilts17 cómo lo tenía previsto.**<br>**DECIDIDO 19/12 (Alfonso): se crea con `tinker`** al instalar, sin cambiar el código. Las órdenes están en el paso 8 de *Instalar `stock`* de `DESPLIEGUE.md`; comprobadas en local con un test temporal (el usuario entra y ve la intranet). | [T] |
| F3 | **Error 500 al guardar un rol sin permisos o un usuario sin roles:** `count(null)` en PHP 8.<br>**En Ginecenter:** F4 (`d653304`). | [C] |
| F4 | **El avatar sale roto en la ficha de usuario y en «Mi perfil»:** `Storage::url()` devuelve `/storage/users/...` sin la subcarpeta `/stock`. En la cabecera sale bien porque va dentro de `url()`.<br>**En Ginecenter:** D3 (`acb01aa`). | [C] |
| F5 | **Las contraseñas solo admiten letras y números** (`alpha_num`). Historias, intervenciones y Belladona ya admiten símbolos; en Ginecenter sigue pendiente. | [C] |
| F6 | **Sin página propia para el 403:** quien entre sin permiso ve la página de Laravel en inglés. Resuelto en Belladona. | [C] |

### C. Despliegue

| # | Hallazgo | Comp. |
|---|---|---|
| D1 | **`db:seed` no se puede repetir:** permisos y roles usan `firstOrCreate`, pero los ajustes y los dos almacenes se crean siempre. Una segunda vez los duplica. En el despliegue se ejecuta **una sola vez**. | [C] |
| D2 | **Select2, las tipografías de Google y `signature_pad` se cargan de internet** (cdnjs, Google Fonts, jsdelivr). Sin conexión en el PC, el único desplegable con select2, el de roles de la ficha de usuario, no funciona. Ninguna pantalla de stock usa `signature_pad`.<br>**En Ginecenter:** D5 (`8e0561c`, select2 en local). | [C] |
| D3 | **`spatie/laravel-backup` sigue en `composer.json`** sin código que lo use. En Ginecenter se quitó con S5 (`c486b4e`). | [C] |

### D. Menores

- **13 `die()`** en controladores heredados (respuestas xhr de archivos, usuarios y roles). Mismo pendiente que en las otras apps.
- **Configuración acepta menos de 5 años de conservación** de la auditoría (`Conservacion::anos()` lo sube a 5 al leerlo, sin avisar). Ginecenter F8 (`38693ff`).
- **`updateSort`:** `gyasys.js` llama a una ruta que no existe. Solo se usa al reordenar adjuntos, y stock no tiene. Ginecenter F3 (`1ea3166`).
- **Cantidades muy pequeñas:** `0,004` pasa la comprobación de «mayor que cero» y se redondea a `0,00`: se registraría un movimiento de cero. Basta comprobar después de redondear.
- **`lotes` sin índice único** (producto, número, caducidad): dos entradas *a la vez* del mismo lote nuevo podrían crear dos lotes iguales. Las existencias sí tienen índice único. Riesgo muy bajo.

## 3. Revisado y sin fallos

- **El servicio de stock (`App\Stock\Stock`)** es el único sitio que cambia existencias: cada operación va en una transacción, bloquea las filas que toca (`lockForUpdate`) y deja un movimiento con usuario, fecha, origen y destino. No deja stock negativo, no deja usar un lote caducado (solo darlo de baja), pide número de historia para los implantables y motivo para ajustes y bajas.
- **Un producto con existencias no se puede enviar a la papelera**, y lo que está en ella sigue saliendo en lotes, códigos y movimientos (`withTrashed`).
- **Rutas nuevas:** todas con sesión y su permiso. Ninguna borra por GET.
- **Vistas nuevas:** escapan los datos. Las etiquetas Code 128 se generan solo con barras, a partir del número interno del lote o del producto.
- **Importador:** `--simular` lo hace todo y lo deshace; lee el Excel sin librerías externas.
- **Tests:** 521, todos bien en local con PHP 8.3.

## 4. Preguntas abiertas

1. ~~**Primer usuario (F2):** cómo lo tenía previsto Hilts17.~~ Con `tinker` (19/12).
2. **Adjuntos:** si stock no va a adjuntar documentos, se puede limitar la subida a la foto de perfil, que simplifica S2.
3. **Excel del inventario inicial:** quién lo tiene.

## 5. Orden propuesto

Antes de instalar en el servidor: **S2, S3, S4 y S5** (seguridad), **F1** (entrada) y **F2** (primer usuario). Después, en cualquier orden: S6, F3 a F6, D2, D3 y los menores. S7, cuando se haga en todas las apps.
