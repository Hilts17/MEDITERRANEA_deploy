# Despliegue en producción: paso a XAMPP 8.4

Fecha: 17/12/2026. Procedimiento para pasar las dos aplicaciones de MEDITERRÁNEA (historias e intervenciones) del XAMPP antiguo a **XAMPP 8.4.28** (PHP 8.4.28, MariaDB 10.11.19, Apache 2.4.71). Sale del de Belladona (`BELLADONA_deploy/DESPLIEGUE.md`, desplegado el 12/12/2026), que a su vez venía del de Ginecenter (04/12/2026).

**Estado:** fase 1 **hecha el 18/12/2026** (XAMPP 8.4.28 en `C:\xampp84`, configurado y sin arrancar). Fase 0 en parte. Las fases siguientes (código, ventana de pruebas y día del cambio) se escriben cuando se tengan los datos de la fase 0. Los valores marcados con ❓ dependen de ella.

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
| Apps antiguas | `C:\xampp\htdocs\historias` e `intervenciones` (`http://<IP>/historias` y `/intervenciones`). **No son clones de git** |
| Otra app: `stock` | `C:\xampp\htdocs\stock`, **Laravel 12 (PHP ^8.2)**, modificada el 17/12/2026. Con PHP 7.4 da error 500. Tiene que pasar al XAMPP nuevo. ❓ De quién es, repositorio y base de datos |
| Volcado publicado | `htdocs\historias\mediterranea_historias.sql` (87 KB, 17/05/2023) **se descarga por la web (200)**. Sacarlo de `htdocs` |
| Bases de datos | `historias` (volcado de 4 MB) e `intervenciones` (32 MB) |
| Archivos subidos | intervenciones, unos 5.833 archivos, **no están en Git**. ❓ Tamaño |
| Firewall de Windows | **Desactivado en los tres perfiles** (dominio, privado y público): hoy se llega desde la red a todo, también a la MariaDB antigua (3306). **Lo gestiona el administrador; no se toca** |
| Visual C++ x64 | 14.44, ya instalado |
| Por comprobar | ❓ Tareas programadas, `.env`, salida a GitHub y Packagist, git y Composer (pasos 0.5 a 0.10) |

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

## Fases siguientes (por escribir)

Se escriben con los datos de la fase 0, partiendo de las fases 2 a 4 de Belladona:

- **Código:** git y Composer, script de despliegue, clones en `C:\mediterranea\<carpeta>`, archivos subidos (sin `migraciones` ni `migracion`, S10), enlace `storage` y `.env`.
- **Ventana de pruebas y día del cambio:** volcado, contraseña de `root`, migraciones (**dos**: `auditoria_y_papelera` y `quita_permiso_migraciones`), `cache:clear`, `config:cache`, comprobar la `APP_KEY` abriendo una paciente antigua, pruebas y servicios de Windows.
- **Vuelta atrás.**

Los pasos de la sección 6 de `REVISION.md` se incorporan aquí.
