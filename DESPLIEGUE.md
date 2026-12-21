# Despliegue en producción: paso a XAMPP 8.4

Fecha: 17/12/2026. Procedimiento para pasar las dos aplicaciones de MEDITERRÁNEA (historias e intervenciones) del XAMPP antiguo a **XAMPP 8.4.28** (PHP 8.4.28, MariaDB 10.11.19, Apache 2.4.71). Sale del de Belladona (`BELLADONA_deploy/DESPLIEGUE.md`, desplegado el 12/12/2026), que a su vez venía del de Ginecenter (04/12/2026).

**Estado: desplegado el 19/12/2026** (sábado por la mañana), directamente con los datos reales, sin ventana de pruebas aparte: el orden fue el de la tabla de abajo. Volcado `C:\migracion\final.sql` (32,8 MB, 09:23), migraciones aplicadas con el script (historias 09:30, intervenciones 09:31), `APP_KEY` comprobada (6.727 nombres legibles, 0 ilegibles), comprobaciones de seguridad bien y sin errores en los registros. Servicios de Windows `Apache2.4` y `mysql` apuntando a `C:\xampp84`, en *Auto*.

| # | Paso | Guía |
|---|---|---|
| 1 | Parar Apache antiguo | 3.1.1 |
| 2 | Copiar los archivos subidos | 2.3 |
| 3 | Volcado de `historias` e `intervenciones` con la MySQL antigua en marcha (no hay más bases: `stock` no tiene ninguna aquí) | 3.1.3 |
| 4 | Parar MySQL antigua | 3.1.4 |
| 5 | MySQL nueva desde el panel y contraseña de `root` (la misma que la antigua) | 3.2 |
| 6 | Cargar el volcado: 39 y 44 tablas, recuentos idénticos a la antigua | 3.3 |
| 7 | Mantenimiento en las dos apps y Apache nuevo (503) | 4.2.1 |
| 8 | Desplegar con el script: las dos migraciones de 2026 en cada app | 3.4 |
| 9 | `APP_KEY` y pruebas | 3.5 |
| 10 | Quitar los servicios antiguos e instalar los nuevos desde el panel | 4.4 |

**Pendiente:** el reinicio de comprobación del paso 4.4, las pruebas en el navegador desde un PC, lo del apartado *Después del cambio* y el inventario inicial de `stock` (instalada el 21/12: *Instalar `stock` (app nueva)*, paso 9).

## Lo aprendido en Ginecenter y Belladona

Ya está incorporado en los pasos de abajo.

1. **XAMPP 8.4 trae desactivadas `zip`, `gd`, `intl` y OPcache** (paso 1.4). Sin `zip`, `composer install` falla.
2. **El `php.ini` de XAMPP repite valores más abajo** que anulan los de arriba: `date.timezone` en `[Date]` y `display_startup_errors` en la parte de módulos (paso 1.4).
3. **El `DocumentRoot` y quitar HTTPS se olvidaron en Belladona** y el primer despliegue dio 404 (paso 1.2).
4. **`C:\xampp84\mysql\data\my.ini` apunta a los datos del XAMPP antiguo** (`c:/xampp/mysql/data`). Si se lanzara `mysqld.exe` a mano, podría estropearlos (paso 1.5).
5. **phpMyAdmin deja de entrar** en cuanto `root` tiene contraseña si no está en modo `cookie` (paso 1.3).
6. **Faltaban git y Composer** en los dos servidores, aunque las apps fueran clones (fase 2).
7. **Los volcados no pueden estar en la carpeta que publica Apache.** Nunca dejar un `.sql` en la carpeta de las apps.
8. **Las `.env` de las apps se cruzan** si no tienen la configuración cacheada. Pasó en producción en Belladona.

## Datos de partida

Comprobado en el servidor el 18/12/2026, salvo lo marcado con ❓.

| | Valor |
|---|---|
| Servidor | **Windows Server 2022** Standard, **PowerShell 5.1**, 754 GB libres en `C:` |
| XAMPP antiguo | `C:\xampp`: PHP 7.4.1, MariaDB 10.4.11, Laravel 5.5. Servicios de Windows **`Apache2.4`** y **`mysql`**, automáticos y en marcha |
| Apache antiguo | `Listen 80` y HTTPS en el **443** (`httpd-ssl.conf` incluido). `DocumentRoot` `C:/xampp/htdocs`. ❓ Si alguien entra por `https://` |
| MariaDB antigua | Puerto **3306**, datos en `C:/xampp/mysql/data`. **Sin `bind-address`: escucha también desde la red.** ❓ Si el firewall lo deja llegar |
| Apps antiguas | `C:\xampp\htdocs\historias` e `intervenciones` (`http://172.26.0.200/historias` y `/intervenciones`). **No son clones de git** |
| Otra app: `stock` | `C:\xampp\htdocs\stock`, **Laravel 12 (PHP ^8.2)**, modificada el 17/12/2026. Con PHP 7.4 da error 500. Tiene que pasar al XAMPP nuevo. ❓ De quién es, repositorio y base de datos |
| Volcado publicado | `htdocs\historias\mediterranea_historias.sql` (87 KB, 17/05/2023) **se descarga por la web (200)**. Sacarlo de `htdocs` |
| Bases de datos | `historias` (volcado de 4 MB) e `intervenciones` (32 MB) |
| Archivos subidos | `storage\app`: intervenciones, 5.837 ficheros y 299 MB; historias, 3 ficheros (casi vacío). **No están en Git** |
| Tareas programadas | **Ninguna** usa XAMPP, PHP, MySQL ni `artisan` (18/12). Tampoco hay copias automáticas de las bases |
| Firewall de Windows | **Desactivado en los tres perfiles** (dominio, privado y público): hoy se llega desde la red a todo, también a la MariaDB antigua (3306). **Lo gestiona el administrador; no se toca** |
| Visual C++ x64 | 14.44, ya instalado |
| Por comprobar | ❓ Copia de las `.env` fuera del servidor (paso 0.6) y si se tocó código en el servidor (paso 0.9) |

## Resumen

Mismo planteamiento que Belladona, que salió bien:

- El XAMPP nuevo se instala **al lado** del antiguo (`C:\xampp84`). El antiguo **no se toca**: es la vuelta atrás.
- Las apps (también `stock`) pasan a `C:\mediterranea\`, fuera de XAMPP, como clones de GitHub. Con las carpetas `historias` e `intervenciones`, las direcciones no cambian.
- **Los dos XAMPP no funcionan nunca a la vez.** El nuevo se configura con los **mismos puertos** que el antiguo, así las direcciones no cambian. Mientras se prepara, el nuevo no se arranca.
- **Preparación (fases 1 y 2), con la clínica trabajando:** instalar y configurar XAMPP, clonar las apps, preparar las `.env` y copiar los archivos subidos.
- **Ventana de pruebas y día del cambio, fuera de horario.** Pueden ser la misma mañana, como en Belladona.
- Las dos apps cambian el mismo día: Laravel 12 no funciona en PHP 7.4.
- **Puertos:** Apache **80** y MariaDB **3306**, los de siempre.

**PowerShell 5.1** (Windows Server 2022): no tiene las limitaciones de PowerShell 4 de Belladona. PHP se llama siempre con la ruta completa (`C:\xampp84\php\php.exe`), porque el `PATH` apunta al PHP antiguo.

---

## Fase 0. Antes de empezar

### En el servidor: recoger estos datos

Nada de esto cambia el servidor. Ejecutar en PowerShell y apuntar el resultado.

1. **Windows y PowerShell:**
   ```powershell
   (Get-WmiObject Win32_OperatingSystem).Caption; $PSVersionTable.PSVersion.ToString(); Get-PSDrive C | Select-Object @{n='LibreGB';e={[math]::Round($_.Free/1GB)}}
   ```
2. **Dónde está el XAMPP antiguo y si Apache y MySQL son servicios:**
   ```powershell
   Get-WmiObject Win32_Service | Where-Object { $_.PathName -match 'httpd|mysqld' } | Select-Object Name, StartMode, State, PathName | Format-List
   ```
   Si no sale nada, se arrancan desde el panel de XAMPP: apuntar si se abre solo al iniciar sesión.
3. **Puertos de Apache y de MariaDB** (cambiar `C:\xampp` si la ruta es otra):
   ```powershell
   Select-String -Path C:\xampp\apache\conf\httpd.conf, C:\xampp\apache\conf\extra\httpd-ssl.conf -Pattern '^\s*(Listen|DocumentRoot)'; Select-String -Path C:\xampp\mysql\bin\my.ini -Pattern '^\s*(port|datadir|bind-address)'
   ```
4. **Qué hay publicado** (las dos apps y cualquier otra aplicación que use este XAMPP):
   ```powershell
   Get-ChildItem C:\xampp\htdocs | Select-Object Name, LastWriteTime
   ```
   **Si hay otras aplicaciones**, apuntarlas: el XAMPP nuevo no las llevará, y habría que decidir qué hacer con ellas antes de seguir.
5. **Tareas programadas que usen XAMPP o `artisan`** (por ejemplo, las copias con `backup:run`, que ya no existe):
   ```powershell
   schtasks /query /fo LIST /v | Select-String -Pattern 'TaskName|Task To Run|Tarea que|Nombre de tarea' | Select-String -Pattern 'xampp|artisan|php|mysql' -Context 1,0
   ```
6. **Las dos `.env`** (`<app>\_laravel\.env`): copiarlas fuera del servidor y guardarlas bien. **La `APP_KEY` de intervenciones es imprescindible:** sin ella no se leen los datos de las pacientes.
7. **Tamaño de los archivos subidos** de cada app:
   ```powershell
   Get-ChildItem C:\xampp\htdocs\<carpeta>\_laravel\storage\app -Recurse -File | Measure-Object Length -Sum | Select-Object Count, @{n='MB';e={[math]::Round($_.Sum/1MB)}}
   ```
8. **Salida a GitHub y a Packagist** (hace falta para clonar y para `composer install`):
   ```powershell
   'ssh.github.com','repo.packagist.org','codeload.github.com','api.github.com' | ForEach-Object { $c = New-Object Net.Sockets.TcpClient; try { $c.Connect($_, 443); "$_ OK" } catch { "$_ FALLA" } finally { $c.Close() } }
   ```
9. **Si alguien ha tocado código en el servidor:** si las apps son clones de git, `git status` en cada una. Si no lo son, comparar fechas recientes en `_laravel\app`, `resources` y `routes`. Lo que haya, se perdería con los clones nuevos.
10. **git y Composer:** `git --version` y `composer --version`. En los otros dos servidores faltaba alguno.

**Comprobar también si hay una versión de XAMPP más nueva** que la 8.4.28 en apachefriends.org. Si la hay, usarla: el procedimiento vale igual, cambiando el número.

### Copia de seguridad completa

Antes de tocar nada: volcado de las dos bases de datos y copia de las dos carpetas de las apps (con `storage`), fuera del servidor.

---

## Fase 1. Instalar y configurar XAMPP 8.4.28 (sin arrancarlo)

La clínica sigue trabajando con el XAMPP antiguo. **En toda esta fase no se arranca ni Apache ni MariaDB nuevos**, porque usarán los mismos puertos que los antiguos.

En los pasos, **`<puerto web>`** y **`<puerto bd>`** son los que se apuntaron en el paso 0.3. Si Apache escucha en el 80, se puede omitir el puerto en las direcciones.

### 1.1 Instalación

**Hecho el 18/12:** PHP 8.4.28, Apache 2.4.71, MariaDB 10.11.19. El Visual C++ ya estaba (14.44).

1. Instalar el *Visual C++ Redistributable 2015-2022 x64* de Microsoft (`https://aka.ms/vs/17/release/vc_redist.x64.exe`).
2. Descargar `xampp-windows-x64-8.4.28-0-VS17-installer.exe` de apachefriends.org.
3. Instalar en **`C:\xampp84`**. Componentes: solo **Apache, MySQL, PHP y phpMyAdmin**. Desmarcar FileZilla, Mercury, Tomcat, Perl, Webalizer y Fake Sendmail. Al terminar, **no abrir el panel**.
4. Comprobar que los programas funcionan en este Windows (solo muestran la versión):
   ```powershell
   & C:\xampp84\php\php.exe -v; & C:\xampp84\apache\bin\httpd.exe -v; & C:\xampp84\mysql\bin\mysqld.exe --version
   ```
5. **No instalar Apache ni MySQL como servicios** hasta el día del cambio: el XAMPP nuevo usa los mismos nombres de servicio que el antiguo (`Apache2.4` y `mysql`).

### 1.2 Apache (`C:\xampp84\apache\conf\httpd.conf`)

**Hecho el 18/12**, con copia `.orig` de cada fichero: `Listen 80`, `DocumentRoot` y `<Directory>` en `C:/mediterranea`, `ServerTokens Prod`, `ServerSignature Off`, módulos `deflate`, `expires`, `filter` y `rewrite`, `Syntax OK`. En este XAMPP las líneas de los módulos son `# LoadModule` (con espacio). **HTTPS sigue activado** como en el antiguo, hasta saber si alguien entra por `https://`.

El puerto de siempre:

```apache
Listen <puerto web>
ServerName localhost:<puerto web>
```

Crear la carpeta `C:\mediterranea`, vacía. Sustituir el `DocumentRoot` y su `<Directory>`, que apuntan a `C:/xampp84/htdocs`:

```apache
DocumentRoot "C:/mediterranea"
<Directory "C:/mediterranea">
    Options -Indexes +FollowSymLinks
    AllowOverride All
    Require all granted
</Directory>
```

`FollowSymLinks` hace falta para el enlace `storage` de cada app. `AllowOverride All`, para los `.htaccess`: sin él quedan abiertos S2 y S3 de `REVISION.md`.

**Quitar HTTPS** si solo se entra por `http://` (❓ paso 0.3). Comentar en `httpd.conf`:

```apache
#Include conf/extra/httpd-ssl.conf
```

No mostrar la versión en las cabeceras ni en las páginas de error (`conf\extra\httpd-default.conf`):

```apache
ServerTokens Prod
ServerSignature Off
```

**Módulos de los `.htaccess`:** `rewrite`, `expires` y `deflate` (este necesita `filter`). XAMPP 8.4 trae `expires` y `deflate` desactivados: quitar el `#` de `LoadModule expires_module modules/mod_expires.so` y de `LoadModule deflate_module modules/mod_deflate.so`. Sin `expires` no actúa F36 y habría que pulsar Ctrl+F5 tras cada despliegue.

Comprobar la configuración y los módulos (no arranca Apache):

```powershell
& C:\xampp84\apache\bin\httpd.exe -t; & C:\xampp84\apache\bin\httpd.exe -M | Select-String 'rewrite|expires|deflate|filter'
```

Tiene que salir `Syntax OK` y los cuatro módulos. Comprobar también las líneas que se olvidaron en Belladona:

```powershell
Select-String -Path C:\xampp84\apache\conf\httpd.conf -Pattern '^\s*(Listen|DocumentRoot|<Directory|#?Include conf/extra/httpd-ssl)' | ForEach-Object { "$($_.LineNumber): $($_.Line.Trim())" }
```

### 1.3 phpMyAdmin

**Hecho el 18/12:** `auth_type = 'cookie'`, `blowfish_secret` aleatorio y `Require local`. El puerto 3306 es el de por defecto.

- En `C:\xampp84\apache\conf\extra\httpd-xampp.conf`, el bloque `<Directory "C:/xampp84/phpMyAdmin">` tiene que tener `Require local` (solo desde el propio servidor).
- En `C:\xampp84\phpMyAdmin\config.inc.php`:
  ```php
  $cfg['Servers'][$i]['auth_type'] = 'cookie';
  $cfg['Servers'][$i]['port'] = '<puerto bd>';
  $cfg['blowfish_secret'] = '<32 caracteres aleatorios>';
  ```
  Para generar el `blowfish_secret`:
  ```powershell
  -join ((48..57) + (65..90) + (97..122) | Get-Random -Count 32 | ForEach-Object { [char]$_ })
  ```

### 1.4 PHP (`C:\xampp84\php\php.ini`)

**Hecho el 18/12**, con copia `.orig`: se comentaron las líneas originales (también las repetidas) y los valores van al final del fichero. `memory_limit = 512M`, como el PHP antiguo (no 256M). Subidas igual que el antiguo: 40M y 20 archivos. Las diez extensiones activas y `error_reporting` 22527.

```ini
display_errors = Off
display_startup_errors = Off
log_errors = On
error_reporting = E_ALL & ~E_DEPRECATED
date.timezone = Europe/Madrid
memory_limit = 256M
max_execution_time = 120

zend_extension = opcache
opcache.enable = 1
opcache.memory_consumption = 128
opcache.validate_timestamps = 1
opcache.revalidate_freq = 2
```

`validate_timestamps = 1` hace que un despliegue se note sin reiniciar Apache.

**Subida de archivos:** mirar en el `php.ini` antiguo los valores de `upload_max_filesize` y `post_max_size` y poner al menos los mismos. Si no, fallarán subidas que hoy funcionan.

Extensiones (quitar el `;` de su línea `extension=...` si falta alguna):

```bat
C:\xampp84\php\php.exe -m
```

Tienen que estar: `pdo_mysql`, `mbstring`, `openssl`, `fileinfo`, `dom`, `gd` (imágenes de las ecografías y de los PDF), `curl` y `zip` (Composer), `intl` y `Zend OPcache`. **En XAMPP 8.4.28 vienen desactivadas `zip`, `gd`, `intl` y OPcache.**

**Cuidado con los valores repetidos:** `date.timezone` vuelve a aparecer en `[Date]` con `Europe/Berlin`, y `display_startup_errors`, en la parte de módulos con `On`. Gana el último. Comprobar los valores que usa PHP de verdad:

```powershell
& C:\xampp84\php\php.exe -i | Select-String '^(display_errors|display_startup_errors|log_errors|error_reporting|date.timezone|memory_limit|upload_max_filesize|post_max_size|opcache.validate_timestamps) '
```

`error_reporting` tiene que salir `22527`.

### 1.5 MariaDB (`C:\xampp84\mysql\bin\my.ini`)

**Hecho el 18/12**, con copia `.orig` de los dos ficheros: puerto 3306, `bind-address=127.0.0.1`, 64M y 256M. `datadir` en `C:/xampp84/mysql/data` con y sin `--defaults-file`.

En `[mysqld]` y en `[client]`:

```ini
port = <puerto bd>
```

Solo en `[mysqld]`:

```ini
bind-address = 127.0.0.1
max_allowed_packet=64M
innodb_buffer_pool_size=256M
```

Las apps están en el mismo servidor, así que MariaDB no tiene que escuchar en la red. Con el `max_allowed_packet` de XAMPP (1M), el volcado de intervenciones puede cortarse al importarlo (*MySQL server has gone away*).

**Corregir `C:\xampp84\mysql\data\my.ini`:** cambiar `datadir=c:/xampp/mysql/data` por `datadir=C:/xampp84/mysql/data`.

Comprobar (no arranca nada):

```powershell
& C:\xampp84\mysql\bin\mysqld.exe --defaults-file=C:\xampp84\mysql\bin\my.ini --print-defaults
```

Tiene que salir el puerto, `--bind-address=127.0.0.1` y el `--datadir` de `C:/xampp84/mysql/data`.

**⚠️ Arrancar siempre el MariaDB nuevo desde el panel o como servicio, nunca `mysqld.exe` a mano sin `--defaults-file`.** Podría abrir los datos del XAMPP antiguo con una versión más nueva (10.11 sobre 10.4) y dejarlos inservibles para la vuelta atrás. Los datos pasan al XAMPP nuevo **con un volcado**, nunca copiando la carpeta `data`.

### 1.6 Panel de control

**No hizo falta:** 80 y 3306 son los puertos por defecto. El panel nuevo no se ha abierto.

Abrir `C:\xampp84\xampp-control.exe` solo para la configuración: en *Config → Service and Port Settings*, poner los puertos de Apache y MySQL. **No pulsar *Start*** ni marcar *Service*. Cerrar el panel, y que no quede en la bandeja del sistema.

### 1.7 Firewall

**El firewall está desactivado en los tres perfiles (18/12).** **No lo tocamos: es cosa del administrador del servidor** (decisión del 18/12). Hay que avisarle de que hoy la MariaDB antigua (3306, sin `bind-address`) se alcanza desde la red. El Apache nuevo no necesita regla. Si algún día se activa, hará falta la regla de abajo para Apache, y ninguna para MariaDB (solo escucha en `127.0.0.1`).

Comprobar si hace falta. Si el Apache antiguo no tiene regla propia y entra igualmente desde la red, hay una regla general que también valdrá para el nuevo (como en Belladona). Para ver las reglas de Apache:

```powershell
Get-NetFirewallApplicationFilter | Where-Object { $_.Program -match 'httpd' } | Select-Object Program
```

Si el antiguo tiene una regla propia, crear la del nuevo (PowerShell como administrador):

```powershell
New-NetFirewallRule -DisplayName "Apache XAMPP 8.4" -Direction Inbound -Program "C:\xampp84\apache\bin\httpd.exe" -Action Allow
```

---

## Fase 2. Código y archivos (sin arrancar nada)

### 2.1 Herramientas y script

Comprobado el 18/12: el servidor sale a GitHub y a Packagist (`github.com`, `ssh.github.com`, `repo.packagist.org`, `codeload.github.com` y `api.github.com`), pero **no tiene ni git ni Composer**.

- **Git para Windows** (`https://git-scm.com/download/win`, *64-bit Git for Windows Setup*), con las opciones por defecto. Trae `ssh` y `ssh-keygen`, que usa el script.
- **Composer** (`https://getcomposer.org/Composer-Setup.exe`). Cuando pregunte por PHP, indicar **`C:\xampp84\php\php.exe`**, no el del XAMPP antiguo. Se instala en `C:\ProgramData\ComposerSetup\bin\composer.phar`, donde lo busca el script.
- Cerrar PowerShell y abrir otra ventana para que vea el `PATH` nuevo.

**El script** (`desplegar.ps1` y `desplegar.cmd` de este repositorio; el de Belladona con los nombres de aquí):

1. Copiarlos a **`C:\mediterranea_despliegue`**. **Nunca dentro de `C:\mediterranea`**: junto al script se guardan los registros y las copias de las bases, con datos de pacientes.
2. Limitar esa carpeta a los administradores.
3. Instalar y desplegar siempre con el mismo usuario de Windows (`Administrador`).

### 2.2 Instalar las apps

**Hecho el 19/12** con `desplegar.cmd -Instalar`: `historias` (`Hilts17/MEDITERRANEA_historias`) e `intervenciones` (`Hilts17/MEDITERRANEA_intervenciones`), en `C:\mediterranea`. Claves de despliegue en `C:\Users\Administrador\.ssh\deploy_<carpeta>`, añadidas por Hilts17 en *Deploy keys*, sin escritura.

### 2.5 `.env` de cada app

**Hecho el 19/12**, a partir de `.env.example` y de la `.env` antigua (`C:\xampp\htdocs\<app>\_laravel\.env`):

- De la antigua: `APP_KEY` (comprobado que es idéntica), `APP_URL` (`http://172.26.0.200/<app>`), `DB_USERNAME=root` y `DB_PASSWORD` (la contraseña de `root` actual: **la MariaDB nueva tiene que tener la misma**).
- De la plantilla: `APP_ENV=production`, `APP_DEBUG=false`, `DB_HOST=127.0.0.1`, `SESSION_COOKIE` propia de cada app, `LOG_CHANNEL=daily`.
- `SESSION_PATH=/historias` y `/intervenciones`.
- Sin `MAIL_*`: las antiguas tenían los valores de ejemplo (`mailtrap`), las apps no envían correo.

### 2.3 Archivos subidos

**Hecho el 19/12** con `robocopy` (código 1 en las dos): historias, 1 fichero; intervenciones, 5.834. Los mismos en origen y destino. En el `storage\app` antiguo solo hay la carpeta `public`: no hay `migraciones` ni `migracion` (S10). Enlace `storage` (*junction*) y `users\default.jpg` presentes en las dos.

En la ventana y el día del cambio se repite y solo copia lo nuevo. En PowerShell:

```powershell
foreach ($a in 'historias','intervenciones') { robocopy "C:\xampp\htdocs\$a\_laravel\storage\app\public" "C:\mediterranea\$a\_laravel\storage\app\public" /E /XF .gitignore /R:1 /W:1 /NP /NFL /NDL | Out-Null; "$a -> código $LASTEXITCODE" }
```

Un código **menor que 8** es correcto.

### 2.6 Pendiente antes de la ventana

- [x] **`stock`**: de quién es, su repositorio y su base de datos. Si usa la MariaDB de este XAMPP, su base va en el volcado (paso 3.1) y hay que instalarla en `C:\mediterranea\stock` como las otras dos. **19/12: no tenía base en el servidor antiguo. Es una app nueva (`Hilts17/MEDITERRANEA_stock`): ver *Instalar `stock` (app nueva)*.**
- [ ] **HTTPS**: si alguien entra por `https://`. Si no, comentar `Include conf/extra/httpd-ssl.conf` en el `httpd.conf` nuevo (paso 1.2).
- [ ] `desplegar.cmd historias -Ensayo` y `desplegar.cmd intervenciones -Ensayo` llegan a *Qué va a entrar* sin errores (no tocan nada).
- [ ] Copia de las dos `.env` antiguas fuera del servidor (paso 0.6).

---

## Fase 3. Ventana de pruebas (fuera de horario)

**Mientras dura, la clínica no tiene las apps.** Calcular unas dos horas. Se prueba sobre una **copia** de las bases: lo que se haga en las pruebas se descarta. Al terminar: **volver al XAMPP antiguo** o **seguir con el cambio** (fase 4) en la misma ventana, como en Belladona.

Tener a mano la contraseña de `root` de la MariaDB antigua: es la de las `.env` y tiene que ser la misma en la nueva.

### 3.1 Parar el XAMPP antiguo y sacar la copia

En PowerShell como administrador:

1. Parar el Apache antiguo (desde aquí nadie entra):
   ```powershell
   Stop-Service Apache2.4
   ```
2. Ver qué bases hay, para no dejarse ninguna (por ejemplo, la de `stock`):
   ```powershell
   & C:\xampp\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 -e "SHOW DATABASES"
   ```
3. Volcado, con la MariaDB antigua en marcha. Añadir a `--databases` las bases que haya además de las del sistema (`information_schema`, `mysql`, `performance_schema`, `phpmyadmin`, `test`):
   ```powershell
   New-Item -ItemType Directory -Force C:\migracion | Out-Null; & C:\xampp\mysql\bin\mysqldump.exe -u root -p -h 127.0.0.1 -P 3306 --single-transaction --routines --events --default-character-set=utf8mb4 --databases historias intervenciones --result-file=C:\migracion\ensayo.sql; "Resultado: $LASTEXITCODE"
   ```
   **Nunca dentro de `C:\mediterranea` ni de `C:\xampp\htdocs`**: tiene datos de pacientes.
4. Parar la MariaDB antigua:
   ```powershell
   Stop-Service mysql
   ```
5. Copiar lo nuevo de los archivos subidos: el `robocopy` del paso 2.3.

### 3.2 Arrancar el XAMPP nuevo y poner la contraseña de root

Abrir el panel nuevo (`C:\xampp84\xampp-control.exe`) y pulsar *Start* en MySQL y en Apache, **sin marcar *Service***.

La primera vez, `root` no tiene contraseña:

```powershell
& C:\xampp84\mysql\bin\mysql.exe -u root -h 127.0.0.1 -P 3306
```

```sql
SELECT user, host FROM mysql.user;
ALTER USER 'root'@'localhost' IDENTIFIED BY '<contraseña root>';
ALTER USER 'root'@'127.0.0.1' IDENTIFIED BY '<contraseña root>';
ALTER USER 'root'@'::1' IDENTIFIED BY '<contraseña root>';
```

Un `ALTER USER` por cada `root` que salga. **Exactamente la contraseña de `root` en la MariaDB antigua**, que es la de las `.env`.

### 3.3 Cargar la copia

Si es una segunda ventana, borrar antes las bases de la anterior. Después:

```powershell
& C:\xampp84\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 --default-character-set=utf8mb4 -e "source C:/migracion/ensayo.sql"; "Resultado: $LASTEXITCODE"
```

`Resultado: 0` indica que se cargó sin errores.

### 3.4 Desplegar: migraciones y cachés

```powershell
C:\mediterranea_despliegue\desplegar.cmd historias
```

Lo mismo con `intervenciones`. En cada app tienen que salir pendientes **exactamente dos** migraciones; si sale alguna más, parar:

| Migración | Qué hace |
|---|---|
| `2026_12_01_000000_auditoria_y_papelera` | Amplía o crea `activity_log`, crea `auditoria_purgas`, añade `deleted_at` a las tablas de la papelera y crea los permisos de auditoría y papelera. No borra ni cambia datos |
| `2026_12_16_000000_quita_permiso_migraciones` | Borra el permiso `migraciones.view`, que no tiene ningún rol ni usuario (S10) |

El script hace una copia de la base antes de migrar (pide `migrar`), vacía la caché (los permisos van en caché), rehace `config:cache` y `view:cache` y comprueba que la app responde. **No usar `php artisan route:cache`** (la raíz da 405; se arregla con `route:clear`).

### 3.5 Pruebas (`http://172.26.0.200/...`)

#### Antes que nada: la `APP_KEY`

- [ ] **Abrir en intervenciones una paciente antigua: se tiene que leer su nombre.** Si sale ilegible o da error, no guardar nada y revisar la `APP_KEY` de la `.env`.

#### Funcionalidad

- [ ] Entrar en las dos apps a la vez desde el mismo navegador: no se cierra la sesión de ninguna ni sale el error 419.
- [ ] Historias: agenda (crear, mover y editar una cita) y una consulta.
- [ ] Intervenciones: listado, una intervención completa, anamnesis, ecografía (se ven las imágenes) y revisión.
- [ ] Descargar un archivo antiguo y subir uno nuevo.
- [ ] Generar un informe PDF.
- [ ] Las pruebas manuales de la sección 5 de `REVISION.md`.
- [ ] Auditoría y papelera: dar los permisos a un rol (la migración no se los da a nadie) y comprobar que se registran los cambios.
- [ ] Revisar `_laravel\storage\logs\laravel-AAAA-MM-DD.log` de cada app.

#### Seguridad (desde otro PC)

- [ ] `/historias/.git/config`, `/intervenciones/poblaciones.csv` y `/historias/storage/files/` → 404.
- [ ] `/historias/_laravel/.env` y `/historias/_laravel/composer.json` → 403.
- [ ] `/phpmyadmin` → 403.
- [ ] Un error de la aplicación no muestra el detalle técnico.

#### Script de despliegue

- [ ] La copia de `C:\mediterranea_despliegue\copias\` termina con `-- Dump completed`.
- [ ] `C:\xampp84\php\php.exe artisan migrate:status` en `_laravel` muestra todas como `Ran`.
- [ ] `logs\despliegues.log` anota `ok, con migraciones`.

### 3.6 Terminar la ventana

**A. Volver al XAMPP antiguo** (el cambio, otro día): en el panel nuevo, *Stop* en Apache y MySQL, cerrar el panel y, en PowerShell como administrador:

```powershell
Start-Service mysql; Start-Service Apache2.4
```

Comprobar desde un PC que las dos apps antiguas funcionan.

**B. Seguir con el cambio:** fase 4. Como nadie ha trabajado desde el volcado del paso 3.1, `ensayo.sql` sirve de volcado final.

---

## Fase 4. Día del cambio

### 4.1 Volcado final (si es otro día que la ventana)

Avisar a los usuarios y repetir el paso 3.1 guardando el volcado como `C:\migracion\final.sql`. Este fichero se guarda: es el estado justo antes del cambio.

### 4.2 Mantenimiento y datos definitivos

1. Mantenimiento en las dos apps (no necesita la base):
   ```powershell
   foreach ($a in 'historias','intervenciones') { & C:\xampp84\php\php.exe "C:\mediterranea\$a\_laravel\artisan" down --render=errors::503 }
   ```
2. Si el XAMPP nuevo no está arrancado: *Start* en MySQL y Apache desde el panel nuevo.
3. Sustituir las bases de las pruebas (la contraseña de `root` se mantiene):
   ```powershell
   & C:\xampp84\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 -e "DROP DATABASE historias; DROP DATABASE intervenciones;"
   & C:\xampp84\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 --default-character-set=utf8mb4 -e "source C:/migracion/final.sql"; "Resultado: $LASTEXITCODE"
   ```
4. Copiar lo nuevo de los archivos subidos (paso 2.3).

### 4.3 Desplegar las dos apps

Como en el paso 3.4. Y la comprobación de la `APP_KEY` del paso 3.5 **antes de dejar entrar a nadie**.

### 4.4 Servicios de Windows

1. Quitar los servicios antiguos (los programas y los datos de `C:\xampp` quedan intactos):
   ```powershell
   sc.exe delete Apache2.4; sc.exe delete mysql
   ```
   No hay tarea programada que abra el panel antiguo (comprobado el 18/12).
2. Abrir el panel nuevo **como administrador**, *Stop* en Apache y MySQL, marcar los dos en la columna *Service* y *Start*.
3. Comprobar que apuntan a `C:\xampp84`, en *Auto* y en marcha:
   ```powershell
   Get-CimInstance Win32_Service | Where-Object PathName -match 'xampp' | Select-Object Name, State, StartMode, PathName
   ```
4. **Reiniciar el servidor** y comprobar que las apps responden sin hacer nada.

### 4.5 Comprobaciones y cierre

1. Desde un PC: entrar en las dos apps, abrir una paciente antigua y descargar un archivo. Repetir las comprobaciones de seguridad.
2. En los equipos, Ctrl+F5 la primera vez. En los siguientes despliegues ya no hace falta (F36).
3. `PATH` del sistema: cambiar `C:\xampp\php` por `C:\xampp84\php`, si está.
4. Dar los permisos de auditoría y papelera a los roles que correspondan.
5. Mover fuera del servidor o borrar `C:\xampp\htdocs\historias\mediterranea_historias.sql` (se descargaba por la web).

## Después del cambio

- [ ] Reinicio del servidor: los servicios arrancan solos y las dos apps responden.
- [ ] Pruebas en el navegador desde un PC (paso 3.5), Ctrl+F5 la primera vez, y `/phpmyadmin` → 403.
- [ ] Permisos de auditoría y papelera a los roles que correspondan (la migración no se los da a nadie).
- [x] **`stock`**: era una app Laravel 12 que no funcionaba con PHP 7.4 (error 500). Ya no se publica: preguntar de quién es e instalarla en `C:\mediterranea\stock` con el script si hace falta. **19/12: es una app nueva de la clínica que hay que desplegar aquí. Pasos en *Instalar `stock` (app nueva)*.** **21/12: instalada en `C:\mediterranea\stock`; falta el inventario inicial (paso 9).**
- [x] **HTTPS**: sigue activado en el Apache nuevo. Si nadie entra por `https://`, comentar `Include conf/extra/httpd-ssl.conf` y reiniciar Apache. **19/12: nadie entra por `https://`. Pasa a *Mejoras para más adelante*.**
- [x] `C:\xampp\htdocs\historias\mediterranea_historias.sql` (2023): ya no se publica, pero tiene que salir del servidor o borrarse. **Borrado el 19/12.** Era estructura y configuración (permisos, roles, ajustes, maestras) y 4 usuarios; ninguna paciente. En `C:\xampp\htdocs\historias\updates\` quedan seis `script*.sql` de 2024 y 2025, fuera del repositorio: solo `ALTER`, sin datos. Se van con `C:\xampp`.
- [x] S8: buscar en `C:\xampp\htdocs\intervenciones\_laravel\storage\app` el CSV con las pacientes descifradas (`intervenciones_pacientes.csv`) y `_laravel\exportar_intervenciones.php`. Borrarlos si están. **19/12: estaban los dos (del 17/11/2026), solo en la carpeta antigua. Borrados.**
- [x] `PATH` del sistema: cambiar `C:\xampp\php` por `C:\xampp84\php`, si está. **19/12: ya tenía `C:\xampp84\php` y ninguna otra ruta de XAMPP.**
- [ ] Avisar al administrador: el firewall de Windows está desactivado y no hay copias automáticas de las bases.
- [ ] Borrar `C:\migracion` cuando la clínica lleve unos días trabajando con normalidad (tiene datos de pacientes).
- [ ] Borrar `C:\xampp` pasadas unas semanas sin problemas.

### Mejoras para más adelante (todas las clínicas)

Anotadas el 19/12/2026 para hacerlas igual en Ginecenter, Belladona y Mediterránea:

- [ ] **HTTPS.** Hoy en las tres se entra solo por `http://`. Aquí el `httpd-ssl.conf` de XAMPP sigue activo en el 443, con el certificado de ejemplo, aunque nadie lo usa; en las otras dos está desactivado.
- [ ] **Un usuario de base de datos para cada app**, en lugar de `root`: cada uno con permisos solo sobre su base, `DB_USERNAME`/`DB_PASSWORD` en cada `.env` y `config:cache` después. Aquí no hay paso preparado: usar el 3.4 del `DESPLIEGUE.md` de Belladona con los nombres de aquí.
- [ ] **`desplegar.ps1` con una base vacía.** Al desplegar una app nueva, `migrate:status` responde «Migration table not found» y el script se para antes de migrar; hoy hay que lanzar antes `artisan migrate:install` (pasó al instalar `stock` en Mediterránea, 21/12/2026). Que el script lo detecte y cree él la tabla `migrations`. Mismo cambio en las tres clínicas.

## Instalar `stock` (app nueva)

Redactado el 19/12/2026. App de almacén de la clínica, hecha por Hilts17 del 10 al 17/12/2026 a partir de una copia de `GINECENTER_citas` sin la parte clínica: almacenes, categorías, proveedores, productos, lotes y movimientos (entradas, salidas, traspasos, ajustes y bajas), alertas de caducidad, lector de códigos de barras (DataMatrix, GS1-128, EAN-13), etiquetas, auditoría y papelera, y un importador del inventario inicial desde Excel.

**Se instala desde cero.** No viene del servidor antiguo: `C:\xampp\htdocs\stock` es una copia que no llegó a funcionar con PHP 7.4 (error 500) y no tiene base de datos. No hay datos ni archivos que traer, y la `APP_KEY` es nueva.

| | |
|---|---|
| Carpeta | `C:\mediterranea\stock` → `http://172.26.0.200/stock` |
| Base de datos | `stock`, nueva y vacía (`utf8mb4_unicode_ci`, la de `config/database.php`) |
| Repositorio | `Hilts17/MEDITERRANEA_stock`, rama `main`. Copia local en `C:\www\lenzz\mediterranea\mediterranea_stock` |
| Laravel / PHP | 12 / `^8.2`. Funciona con el PHP 8.4 del XAMPP nuevo |

### Antes de instalar

- [x] **`.htaccess` de la raíz, en el repositorio.** Commit `e5752cf`, subido el 19/12 (S1 de `REVISION-stock.md`). Es el de antes de la revisión: no tiene `Options -Indexes` ni las reglas que devuelven 404 para `.git`, `.env`, `*.sql`, `*.csv`… y para `storage/files` (S2 y S3; en historias e intervenciones, commit `d4eea0b`/`4a7ceba`). Como el script clona el repositorio con su `.git` dentro de la carpeta que publica Apache, **`/stock/.git/config` se podría descargar**. Hay que traer el de historias antes de instalar. El de `_laravel` deja pasar a `127.0.0.1`; el de historias no hace excepciones. **19/12: copiados los dos de historias, idénticos (commit `e5752cf`, subido).** Comprobado que no bloquean nada que use `stock`: no adjunta archivos a fichas, solo avatares (`storage/users`, públicos). Los tests de historias que los cubren (`CacheDelNavegadorTest`, `SubidaDeArchivosTest`) no se han traído: el segundo prueba también la validación de la subida (S2), que `stock` no tiene en `FilesController`; va con la revisión del código.
- [x] **Revisión del código.** Hecha el 19/12: `REVISION-stock.md`. Corregido todo lo que había que hacer antes de instalar (S1 a S5, F1; F2 con `tinker`) y, después, S6, F3 a F7, D2, D3 y los menores. Batería completa en local con PHP 8.3: 598 pruebas sin fallos (tras S6 a D3). Queda lo común a todas las apps: S7, los `die()` y las tipografías de Google.
- [x] **Primer usuario.** Ni las migraciones ni `DatabaseSeeder` crean usuarios, y `DatosDePruebaSeeder` se niega a ejecutarse en producción. **Decisión del 19/12: se crea con `tinker` en el paso 8** (F2 de `REVISION-stock.md`).
- [ ] **Excel del inventario inicial:** quién lo tiene y si está completo (hoja `Inventario`).
- [x] Hilts17 tiene que añadir la clave de despliegue en el repositorio (el script la genera y dice dónde), sin escritura, como en las otras dos. **21/12: añadida; instalación hecha (paso 2).**

### Pasos en el servidor

**Estado (21/12):** instalada. Pasos 1 a 8 y 10 hechos: la app responde en `http://172.26.0.200/stock`, `.git` da 404 y la `.env` 403, sin errores en el log; el primer usuario entra y la sesión no se cruza con las de historias e intervenciones. `db:seed` cargó 4 roles, 51 permisos, 9 ajustes y 2 almacenes. **Falta el paso 9** (inventario inicial), a la espera del Excel de la clínica. En el paso 6 hizo falta `migrate:install` antes del script (ver el paso).

En PowerShell como administrador, con el usuario `Administrador`. La clínica puede seguir trabajando: no se para ninguna de las otras dos apps.

1. **Crear la base vacía** (pide la contraseña de `root`):
   ```powershell
   & C:\xampp84\mysql\bin\mysql.exe -u root -p -h 127.0.0.1 -P 3306 -e "CREATE DATABASE stock CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
   ```
2. **Instalar** con el script: clona el repositorio, instala las dependencias y crea el enlace `storage`. Carpeta `stock`, repositorio `Hilts17/MEDITERRANEA_stock`:
   ```powershell
   C:\mediterranea_despliegue\desplegar.cmd -Instalar
   ```
3. **Avatar por defecto.** El repositorio no trae `users\default.jpg` (en las otras dos vino de la instalación antigua):
   ```powershell
   Copy-Item C:\mediterranea\historias\_laravel\storage\app\public\users\default.jpg C:\mediterranea\stock\_laravel\storage\app\public\users\
   ```
4. **`.env`**: copiar `C:\mediterranea\stock\_laravel\.env.example` a `.env` y cambiar:
   - `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=http://172.26.0.200/stock`.
   - `LOG_CHANNEL=daily` (la plantilla trae `stack`).
   - `DB_DATABASE=stock`, `DB_USERNAME=root` y `DB_PASSWORD` (la de `root`, como en las otras dos).
   - `SESSION_PATH=/stock`. `SESSION_COOKIE=sesion_mediterranea_stock` ya es propia: no coincide con la de las otras dos.
   - La `APP_KEY` se genera en el paso siguiente.
5. **`APP_KEY` nueva**, en `C:\mediterranea\stock\_laravel`:
   ```powershell
   & C:\xampp84\php\php.exe artisan key:generate --force
   ```
   Después, guardar una copia de la `.env` fuera del servidor, como las otras (paso 0.6). **La `APP_KEY` no se cambia nunca más.**
6. **Desplegar**: comprueba la `.env`, aplica las migraciones y rehace las cachés. Antes, crear la tabla `migrations` vacía: con la base vacía, el script se para en `migrate:status` («Migration table not found»; 21/12). En `C:\mediterranea\stock\_laravel`:
   ```powershell
   & C:\xampp84\php\php.exe artisan migrate:install
   C:\mediterranea_despliegue\desplegar.cmd stock
   ```
   Tienen que salir pendientes **exactamente seis** migraciones, todas de creación de tablas:

   | Migración | Qué hace |
   |---|---|
   | `2026_12_10_000001_create_tablas_base` | Usuarios, roles y permisos, ajustes, archivos, sesiones, auditoría y papelera |
   | `2026_12_10_000002_create_tablas_catalogo` | Almacenes, categorías, proveedores y productos |
   | `2026_12_16_000001_create_tablas_stock` | Lotes, existencias y movimientos |
   | `2026_12_16_000002_anade_permisos_de_stock` | Permisos de stock |
   | `2026_12_17_000001_create_tablas_codigos` | Códigos de producto y números de serie |
   | `2026_12_17_000002_anade_permiso_de_etiquetas` | Permiso de imprimir etiquetas |

7. **Datos iniciales**: permisos, roles (Administración, Responsable de almacén, Personal sanitario y Solo consulta), ajustes y los dos almacenes. Sin usuarios. En `C:\mediterranea\stock\_laravel`:
   ```powershell
   & C:\xampp84\php\php.exe artisan db:seed --force; & C:\xampp84\php\php.exe artisan cache:clear
   ```
   **No ejecutar `DatosDePruebaSeeder`**: crea usuarios y datos de prueba.
8. **Primer usuario**, con `tinker` (decisión del 19/12). Será superadministrador: con él la clínica da de alta a los demás usuarios y sus roles desde la app. En `C:\mediterranea\stock\_laravel`:
   ```powershell
   & C:\xampp84\php\php.exe artisan tinker
   ```
   Y dentro de `tinker`, una línea, con los datos reales:
   ```php
   $u = new App\Models\User; $u->name = '<nombre>'; $u->email = '<correo>'; $u->password = bcrypt('<contraseña>'); $u->super_admin = true; $u->save();
   ```
   Tiene que responder `= true`. Salir con `exit`. La contraseña puede llevar símbolos; si lleva un apóstrofo, escribirlo como `\'` dentro de las comillas. `tinker` guarda lo escrito en su historial, en el perfil del usuario de Windows: **cambiar la contraseña desde «Mi perfil» la primera vez que se entre**. Comprobado en local con los tests: el usuario entra y ve la intranet, los usuarios y las existencias.
9. **Inventario inicial**: dejar el Excel fuera de `C:\mediterranea` y probar primero con `--simular`, que lo hace todo, enseña el informe y lo deshace:
   ```powershell
   & C:\xampp84\php\php.exe artisan stock:importar-inventario "C:\<carpeta>\<Excel>.xlsx" --usuario=<correo del primer usuario> --simular
   ```
   Si el informe está bien, repetirlo sin `--simular`. Después, borrar el Excel del servidor si no hace falta.
10. **Comprobaciones**, desde un PC:
    - `http://172.26.0.200/stock` muestra la pantalla de entrada (F1 de `REVISION-stock.md`); «Entrar» lleva al login. Entrar con el primer usuario.
    - Con `stock` abierta, entrar en historias e intervenciones en el mismo navegador: no se cierra ninguna sesión ni sale el error 419.
    - `/stock/.git/config` → 404 y `/stock/_laravel/.env` → 403.
    - Revisar `_laravel\storage\logs\laravel-AAAA-MM-DD.log`.

`C:\xampp\htdocs\stock` se queda como está y se borra con `C:\xampp`.

## Vuelta atrás

Si algo grave falla después del cambio. En PowerShell como administrador:

```powershell
Stop-Service Apache2.4, mysql; sc.exe delete Apache2.4; sc.exe delete mysql
& C:\xampp\apache\bin\httpd.exe -k install -n Apache2.4; & C:\xampp\mysql\bin\mysqld.exe --install mysql --defaults-file=C:\xampp\mysql\bin\my.ini
sc.exe config Apache2.4 start= auto; sc.exe config mysql start= auto; Start-Service mysql; Start-Service Apache2.4
```

Comprobar con el `Get-CimInstance` del paso 4.4 que apuntan a `C:\xampp`. La base antigua está como quedó en el volcado final. **Lo grabado en la versión nueva después del cambio se pierde**: decidirlo el primer día. **No usar `migrate:rollback`**: borra la auditoría.

No borrar `C:\xampp` hasta pasadas unas semanas sin problemas.
