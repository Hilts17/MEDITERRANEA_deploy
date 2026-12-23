# CASTELLÓN: despliegue en producción, paso a XAMPP 8.4

Paso de las dos aplicaciones de CASTELLÓN (historias e intervenciones) del XAMPP antiguo (PHP 7.4, Laravel 5.5) a **XAMPP 8.4.28** con Laravel 12. Se siguió el procedimiento de Valencia (`DESPLIEGUE.md`), donde está el detalle de cada paso. Aquí queda lo que se hizo y lo que es propio de este servidor.

**Estado: desplegado el 23/12/2026**, en una tarde, directamente con los datos reales y sin ensayo previo en local. Historias se desplegó a las 17:30 e intervenciones a las 17:32. Probado después desde el navegador y reiniciado el servidor: todo arranca solo.

## Cómo estaba

| | |
|---|---|
| Sistema | Windows 11 Pro, PowerShell 5.1, 871 GB libres |
| XAMPP antiguo | `C:\xampp`: PHP 7.4.26, MariaDB 10.4.22. Servicios `Apache2.4` y `mysql`, automáticos. Puertos 80, 443 y 3306 |
| Origen | Montado en **junio de 2025** a partir de una copia de Mediterránea. Por eso las `.env` tenían la dirección de Valencia y la tabla `files` arrastra registros de allí |
| Base de datos | Estructura casi igual a la de Mediterránea, con diferencias (D10 de `REVISION.md`) |

## Lo que se hizo

| # | Paso | Resultado |
|---|---|---|
| 1 | Comparar las bases con las de Mediterránea (volcados del 15/12) y escribir la migración que las iguala (D10) | `2026_12_22_000000_iguala_estructura_castellon` en H e I |
| 2 | Instalar XAMPP 8.4.28 en `C:\xampp84`: Apache, MySQL, PHP y phpMyAdmin | El Visual C++ ya estaba |
| 3 | Apache: `DocumentRoot` en `C:/mediterranea`, sin listados, `AllowOverride All`, módulos `deflate`, `expires`, `filter` y `rewrite`, sin mostrar la versión | `Syntax OK` |
| 4 | phpMyAdmin con usuario y contraseña (`cookie`) y `Require local` | |
| 5 | PHP: los mismos valores que en Mediterránea. Límites iguales a los del PHP antiguo (512M, 40M, 40M, 20) | Ninguna extensión falta |
| 6 | MariaDB: `bind-address=127.0.0.1`, `max_allowed_packet=64M`, `innodb_buffer_pool_size=256M` y `data\my.ini` corregido | |
| 7 | Git 2.56.1 y Composer 2.11.4 (para todos los usuarios, con el PHP nuevo) | |
| 8 | Script en `C:\mediterranea_despliegue`, solo para administradores | |
| 9 | Claves de despliegue en `C:\Users\medit\.ssh\deploy_<app>`, sin escritura en GitHub. Clonar H e I | `d0b1a42` y `75d3300` |
| 10 | `.env` nuevas: `APP_KEY` y usuario de la base, de las antiguas; el resto, de la plantilla. `APP_URL` corregida a `192.168.1.200` | `APP_KEY` idéntica en las dos |
| 11 | Archivos subidos, con `robocopy`: 1 en H y 10 en I | Los mismos en origen y destino |
| 12 | Parar Apache y sacar el volcado `C:\migracion\final.sql` (7 MB) | 37 y 44 tablas |
| 13 | Parar la MariaDB antigua, arrancar la nueva, cargar el volcado y crear `UserMedCastellon` | Mismos recuentos |
| 14 | Desplegar H e I con el script: tres migraciones en cada una | `DONE`, responden 200 |
| 15 | Comprobar la `APP_KEY` | 1.395 pacientes, todas legibles (nombre, DNI, móvil, SIP y código de Castellón) |
| 16 | Servicios de Windows del XAMPP nuevo y contraseña de `root` | Automáticos, en `C:\xampp84` |
| 17 | Comprobaciones de seguridad y reinicio | `.env` y `composer.json`, 403; `.git`, `storage/files` y `poblaciones.csv`, 404 |

**Recuentos en el momento del cambio:** I, 1.395 pacientes y 1.037 intervenciones; H, 4 pacientes y 3.211 citas.

**Copias de seguridad de la configuración:** al lado de cada fichero cambiado en `C:\xampp84` hay un `.orig` con el original.

### Particularidades

- **`UserMedCastellon`.** En la MariaDB antigua tenía todos los permisos y desde cualquier equipo. En la nueva solo tiene permisos sobre `historias` e `intervenciones`, y solo desde el propio servidor. Un volcado de las bases no lo incluye: al montar otra MariaDB hay que crearlo.
- **`root`** tiene la misma contraseña que `UserMedCastellon` (decisión de Alfonso). Si se cambia una, la otra no cambia sola.
- **`httpd.conf` incluye dos veces `httpd-default.conf`** (líneas 536 y 540). Es inofensivo.
- **HTTPS** sigue activado en el 443 con el certificado de ejemplo de XAMPP, como en Mediterránea.
- **Registros de Valencia en `files` (I).** De los 2.367 del volcado del 15/12, 2.358 son de la copia de junio de 2025. No están enlazados a ninguna ficha de Castellón y sus archivos no están en el servidor. Los nombres de archivo podrían llevar datos de pacientes de Valencia. **No se han tocado.**
- **El SQL que enseña el script antes de migrar no es exacto.** En la vista previa Laravel no consulta la base: enseña como pendientes cosas que ya existen y no enseñó la retirada de `como_conoce_id`. Lo que vale es la lista de migraciones y que acaben en `DONE`.

## Pendiente

**Nuestro**

- [ ] **Instalar `stock`**: falta el acceso a GitHub de su clave de despliegue. Pasos más abajo.
- [ ] **F38: 24 PDF de intervenciones dicen «En Valencia, a…».** Aplazado por Alfonso el 23/12. La app antigua también lo ponía.
- [ ] Confirmar que `http://192.168.1.200/phpmyadmin` da 403 desde otro equipo (desde el propio servidor da 200, y es correcto).
- [ ] Confirmar que hay copia de las dos `.env` fuera del servidor.
- [ ] Repetir la comparación de estructura con Mediterránea sobre la base ya migrada. Hasta ahora solo se sabe que las migraciones terminaron bien.
- [ ] Borrar `C:\migracion` (datos de pacientes) y `C:\xampp` pasadas unas semanas sin problemas.

**De la clínica**

- [ ] **Ajustes de los informes** (I, *Configuración → Informes*): dirección, código postal, población y teléfono son los de Valencia y salen en la cabecera de los informes. Según el pie de los propios PDF serían Passeig Ribalta, 13 baix · 12001 · Castellón · 964 25 37 33. Confirmarlos.
- [ ] **Permisos de los roles** en historias: `gestion`, `recepcion` e `historias` tienen menos que en Mediterránea. También los de auditoría, papelera, UMR y urología, que las migraciones no dan a nadie.
- [ ] **Tipos de consulta activados** (H): Castellón tiene activadas femenina, masculina, holoterapia y nutrición; Mediterránea, no.
- [ ] ¿Es normal que no se haya subido ningún archivo en intervenciones desde junio de 2025?
- [ ] ¿Se borran los registros de Valencia de la tabla `files`?

## Instalar `stock` (app nueva)

Igual que en Valencia: `DESPLIEGUE.md`, *Instalar `stock` (app nueva)*. Se instala desde cero y no hay que parar las otras dos. **Confirmar antes con la clínica que quieren un almacén separado del de Valencia:** son dos instalaciones distintas, sin traspasos entre ellas.

Lo que cambia aquí:

1. **La clave** ya está generada en `C:\Users\medit\.ssh\deploy_stock`. Hilts17 tiene que añadir la `.pub` en las *Deploy keys* de `Hilts17/MEDITERRANEA_stock`, sin escritura. Después:
   ```powershell
   C:\mediterranea_despliegue\desplegar.cmd stock -Instalar
   ```
2. **La base**: además de crearla, dar permisos a `UserMedCastellon`, que solo los tiene sobre las otras dos. Con `root` (pide la contraseña):
   ```powershell
   & C:\xampp84\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 -e 'CREATE DATABASE stock CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci; GRANT ALL PRIVILEGES ON stock.* TO UserMedCastellon@localhost; GRANT ALL PRIVILEGES ON stock.* TO UserMedCastellon@127.0.0.1'
   ```
3. **La `.env`**: `APP_URL=http://192.168.1.200/stock`, `DB_USERNAME=UserMedCastellon` y su contraseña. La `APP_KEY` se genera nueva: **no copiar la de Valencia**.
4. Con la base vacía, lanzar `artisan migrate:install` antes del script (el paso 6 de Mediterránea).

## Despliegues futuros

Como administrador, con el usuario `medit`. **Primero el ensayo**, que no toca nada:

```powershell
C:\mediterranea_despliegue\desplegar.cmd historias -Ensayo
C:\mediterranea_despliegue\desplegar.cmd historias
```

Lo mismo con `intervenciones`. El script despliega lo que haya en `main`, que es común con Mediterránea: **mirar qué commits entran**, porque pueden venir de un cambio pensado para la otra clínica.

⚠️ El 23/12 había en `MEDITERRANEA_intervenciones` una rama `entrega/mediterranea-2026-12`, sin unir a `main`, con un commit de Victor Saenz que cifra los datos de las pacientes con una clave propia. Si se une, **no desplegar sin revisar antes cómo afecta a los datos ya cifrados** de Castellón.

## Vuelta atrás

Solo si algo grave falla. **Se pierde todo lo grabado desde el 23/12 por la tarde**, así que cada día que pasa tiene menos sentido. La base antigua está en `C:\xampp`, como quedó en el volcado final. En PowerShell como administrador:

```powershell
Stop-Service Apache2.4, mysql; sc.exe delete Apache2.4; sc.exe delete mysql
& C:\xampp\apache\bin\httpd.exe -k install -n Apache2.4; & C:\xampp\mysql\bin\mysqld.exe --install mysql --defaults-file=C:\xampp\mysql\bin\my.ini
sc.exe config Apache2.4 start= auto; sc.exe config mysql start= auto; Start-Service mysql; Start-Service Apache2.4
```

Comprobar que los servicios apuntan a `C:\xampp`:

```powershell
Get-CimInstance Win32_Service | Where-Object PathName -match 'xampp' | Select-Object Name, State, StartMode, PathName
```
