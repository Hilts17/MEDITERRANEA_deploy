<#
.SYNOPSIS
    Instala o actualiza en el servidor las aplicaciones de C:\mediterranea desde GitHub.

.DESCRIPTION
    Sin parámetros muestra un menú con las aplicaciones que encuentra en
    C:\mediterranea (cada carpeta que es un repositorio git con Laravel en
    _laravel) y la opción de instalar una nueva.

    Desplegar: actualiza una aplicación ya instalada (código, dependencias,
    migraciones con copia previa de la base y cachés).

    Instalar: pide la carpeta y el repositorio de GitHub y prepara la
    aplicación (clave de despliegue, clonado, dependencias y enlace storage).
    La .env y la copia de los archivos subidos se hacen a mano; después se
    despliega.

    El script tiene que estar FUERA de C:\mediterranea, que es lo que publica
    Apache: junto a él se guardan los registros y las copias de las bases.

.EXAMPLE
    .\desplegar.ps1
    .\desplegar.ps1 historias -Ensayo
    .\desplegar.ps1 -Instalar
#>
param(
    # Carpeta de la aplicación dentro de -Raiz (por ejemplo historias).
    [Parameter(Position = 0)]
    [string]$App = '',

    # Muestra lo que entraría, sin tocar la aplicación ni la base de datos.
    [switch]$Ensayo,

    # Instala la aplicación en lugar de actualizarla.
    [switch]$Instalar,

    [string]$Raiz      = 'C:\mediterranea',
    [string]$Php       = 'C:\xampp84\php\php.exe',
    [string]$Composer  = 'C:\ProgramData\ComposerSetup\bin\composer.phar',
    [string]$MysqlDump = 'C:\xampp84\mysql\bin\mysqldump.exe',
    [string]$Rama      = 'main'
)

$ErrorActionPreference = 'Stop'
# La consola en UTF-8 solo desde Windows 10: en Windows Server 2012 R2 (8.1), con la
# página 65001 Write-Host falla al escribir acentos (error Win32 0x1F, visto el 11/12).
# Allí se usa la página OEM del sistema (850 en español). Hay que volver a ponerla
# después de cada programa: PHP pone la consola en UTF-8 al arrancar y no la deja como
# estaba (visto el 12/12 al mostrar el SQL de una migración). Solo afecta a cómo se ven
# los acentos de lo que escriben git, composer o artisan.
$script:PaginaOem = 0
if ([Environment]::OSVersion.Version.Major -lt 10) {
    $script:PaginaOem = [Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
}

function Reset-Consola {
    if (-not $script:PaginaOem) { return }
    try { [Console]::OutputEncoding = [System.Text.Encoding]::GetEncoding($script:PaginaOem) } catch {}
    try { & chcp.com $script:PaginaOem | Out-Null } catch {}
}

if ($script:PaginaOem) { Reset-Consola }
else { try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {} }

# Instalación antigua: si la app existe ahí, el robocopy que se indica al
# terminar de instalar sale con la ruta ya puesta.
$RaizAntigua = 'C:\xampp\htdocs'

$CarpetaLogs   = Join-Path $PSScriptRoot 'logs'
$CarpetaCopias = Join-Path $PSScriptRoot 'copias'
$script:Log     = $null
$script:Bloqueo = $null

# Estado del despliegue: sirve para explicar cómo volver atrás si algo falla.
$script:EnMantenimiento = $false
$script:EnMarcha        = $false
$script:CommitAnterior  = ''
$script:Volcado         = ''
$script:Migrado         = $false

# --- Salida y registro -------------------------------------------------------

function Write-Linea([string]$Texto, [string]$Color = 'Gray') {
    try { Write-Host $Texto -ForegroundColor $Color -ErrorAction Stop }
    catch {
        # La consola se ha quedado en UTF-8 (ver Reset-Consola): se corrige y se repite;
        # si aun así falla, la línea sale sin acentos. El registro la guarda completa.
        Reset-Consola
        try { Write-Host $Texto -ForegroundColor $Color -ErrorAction Stop }
        catch {
            $sin = ($Texto.Normalize([Text.NormalizationForm]::FormD) -replace '\p{Mn}', '') -replace '[^\x09\x20-\x7E]', '?'
            try { Write-Host $sin -ForegroundColor $Color -ErrorAction Stop } catch {}
        }
    }
    if ($script:Log) { Add-Content -LiteralPath $script:Log -Value $Texto -Encoding UTF8 }
}
function Write-Titulo([string]$Texto) { Write-Linea ''; Write-Linea "== $Texto" 'White' }
function Write-Bien([string]$Texto)   { Write-Linea "  $Texto" 'Green' }
function Write-Aviso([string]$Texto)  { Write-Linea "!! $Texto" 'Yellow' }
function Write-Fallo([string]$Texto)  { Write-Linea $Texto 'Red' }

# --- Ejecución de programas --------------------------------------------------

# PowerShell 5.1 no se detiene cuando falla un programa externo: hay que mirar
# su código de salida. Muchos (git, composer) escriben mensajes normales por la
# salida de error, así que dentro de la función esa salida no se trata como fallo.
function Invoke-Programa {
    param(
        [string]$Programa,
        [string[]]$Argumentos,
        [switch]$Callado,       # no muestra la salida (salvo que falle)
        [switch]$Tolerar        # no lanza error; el que llama mira .Codigo
    )

    $ErrorActionPreference = 'Continue'
    $salida = New-Object System.Collections.Generic.List[string]

    & $Programa @Argumentos 2>&1 | ForEach-Object {
        # Cada línea de stderr llega como ErrorRecord; una vacía se convierte en el texto
        # "System.Management.Automation.RemoteException". Se toma el mensaje tal cual.
        $linea = if ($_ -is [System.Management.Automation.ErrorRecord]) { $_.Exception.Message } else { "$_" }
        $salida.Add($linea)
        if (-not $Callado) { Write-Linea "    $linea" 'DarkGray' }
    }
    $codigo = $LASTEXITCODE
    Reset-Consola

    if ($codigo -ne 0 -and -not $Tolerar) {
        if ($Callado) { $salida | ForEach-Object { Write-Linea "    $_" 'DarkGray' } }
        throw "Ha fallado (código $codigo): $(Split-Path $Programa -Leaf) $($Argumentos -join ' ')"
    }

    [pscustomobject]@{ Codigo = $codigo; Salida = $salida.ToArray() }
}

function Invoke-Git {
    param([string[]]$Argumentos, [switch]$Callado, [switch]$Tolerar)
    Invoke-Programa 'git' (@('-C', $script:Carpeta) + $Argumentos) -Callado:$Callado -Tolerar:$Tolerar
}

function Invoke-Artisan {
    param([string[]]$Argumentos, [switch]$Callado, [switch]$Tolerar)
    Invoke-Programa $Php (@('artisan') + $Argumentos + @('--no-interaction', '--no-ansi')) -Callado:$Callado -Tolerar:$Tolerar
}

# Lo que decide si hay migraciones pendientes es el código de salida de
# "migrate:status --pending=1" (1 si las hay), no el texto, que Laravel ajusta
# al ancho de la ventana. El texto solo sirve para mostrar los nombres. Como un
# error de conexión también sale con 1, si no se leen nombres se para.
function Get-MigracionesPendientes {
    $r = Invoke-Artisan @('migrate:status', '--pending=1') -Callado -Tolerar
    if ($r.Codigo -eq 0) { return @() }

    $nombres = @($r.Salida | Where-Object { $_ -match '\bPending\s*$' } | ForEach-Object { ($_.Trim() -split '\s+')[0] })
    if ($r.Codigo -eq 1 -and $nombres.Count) { return $nombres }

    $r.Salida | ForEach-Object { Write-Linea "    $_" 'DarkGray' }
    throw 'No se ha podido saber qué migraciones faltan (artisan migrate:status). Revisar la conexión con la base de datos.'
}

function Test-Herramientas {
    if (-not (Test-Path -LiteralPath $Php))      { throw "No encuentro PHP en $Php (parámetro -Php)." }
    if (-not (Test-Path -LiteralPath $Composer)) { throw "No encuentro composer.phar en $Composer (parámetro -Composer)." }
    if (-not (Test-Path -LiteralPath $MysqlDump)) { throw "No encuentro mysqldump en $MysqlDump (parámetro -MysqlDump)." }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { throw 'git no está en el PATH.' }

    $v = Invoke-Programa $Php @('-r', 'echo PHP_VERSION;') -Callado
    $version = ($v.Salida -join '').Trim()
    if ($version -notmatch '(\d+\.\d+\.\d+)' -or [version]$Matches[1] -lt [version]'8.2.0') { throw "Hace falta PHP 8.2 o superior y $Php es $version" }
    Write-Bien "PHP $version"
}

# --- .env --------------------------------------------------------------------

function Read-DotEnv([string]$Ruta) {
    $valores = @{}
    foreach ($linea in Get-Content -LiteralPath $Ruta -Encoding UTF8) {
        if ($linea -notmatch '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=(.*)$') { continue }
        $nombre = $Matches[1]
        $valor  = $Matches[2].Trim()
        if ($valor -match '^"((?:[^"\\]|\\.)*)"' ) { $valor = $Matches[1] -replace '\\(["\\])', '$1' }
        elseif ($valor -match "^'([^']*)'")        { $valor = $Matches[1] }
        else                                       { $valor = ($valor -replace '\s+#.*$', '').Trim() }
        $valores[$nombre] = $valor
    }
    $valores
}

# Lo que se hace a mano tras instalar: la .env y la copia de los archivos subidos.
function Test-Instalacion {
    $cfg = Read-DotEnv (Join-Path $script:Laravel '.env')

    $faltan = @('APP_KEY', 'APP_URL', 'DB_HOST', 'DB_PORT', 'DB_DATABASE', 'DB_USERNAME' | Where-Object { -not $cfg[$_] })
    if ($faltan.Count) { throw "Faltan en la .env: $($faltan -join ', ') (DESPLIEGUE.md, 2.5)." }
    if ($cfg['APP_KEY'] -notlike 'base64:*') {
        throw 'APP_KEY no empieza por base64:. Tiene que ser el de la instalación anterior o no se abrirán los documentos encriptados.'
    }
    if ($cfg['APP_DEBUG'] -match '^(true|1|on|yes)$') { Write-Aviso 'APP_DEBUG está activado: los errores enseñarían datos de pacientes.' }
    Write-Bien '.env con APP_KEY, APP_URL y DB_*'

    if (-not (Test-Path -LiteralPath (Join-Path $script:Laravel 'storage\app\public\users\default.jpg'))) {
        Write-Aviso 'Falta storage\app\public\users\default.jpg: ¿se han copiado los archivos subidos? (DESPLIEGUE.md, 2.3)'
    }
    $enlace = Get-Item -LiteralPath (Join-Path $script:Carpeta 'storage') -Force -ErrorAction SilentlyContinue
    if (-not $enlace -or -not ($enlace.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Write-Aviso 'Falta el enlace storage: no se verán los avatares. Se crea con la opción de instalar.'
    }
}

# --- Despliegue a medias -----------------------------------------------------

# Mientras un despliegue no termina, se guarda de qué versión se partía y qué
# copia se hizo. Así, al repetirlo, la vuelta atrás sigue apuntando al principio.
function Get-FicheroEstado([string]$Nombre) { Join-Path $CarpetaLogs "pendiente-$Nombre.json" }

function Save-Estado([string]$Nombre) {
    @{ Commit = $script:CommitAnterior; Volcado = $script:Volcado; Migrado = $script:Migrado } |
        ConvertTo-Json | Set-Content -LiteralPath (Get-FicheroEstado $Nombre) -Encoding UTF8
}

# Impide dos ejecuciones a la vez sobre la misma aplicación. El fichero queda
# abierto en exclusiva hasta que termina el script (o se cierra la ventana).
function Lock-Aplicacion([string]$Nombre) {
    $ruta = Join-Path $CarpetaLogs "bloqueo-$Nombre.lock"
    try { $script:Bloqueo = [IO.File]::Open($ruta, 'OpenOrCreate', 'ReadWrite', 'None') }
    catch { throw "Ya hay otra ejecución de este script con $Nombre en marcha. Esperar a que termine." }
}

# --- Copia de la base antes de migrar ----------------------------------------

function Backup-BaseDatos([string]$Nombre) {
    if (-not (Test-Path -LiteralPath $MysqlDump)) { throw "No encuentro mysqldump en $MysqlDump" }

    $cfg = Read-DotEnv (Join-Path $script:Laravel '.env')

    New-Item -ItemType Directory -Force $CarpetaCopias | Out-Null
    $fichero = Join-Path $CarpetaCopias ('{0}-{1:yyyyMMdd-HHmmss}.sql' -f $Nombre, (Get-Date))

    # La contraseña va por variable de entorno para que no aparezca en la línea
    # de comandos ni en el registro.
    $anterior = $env:MYSQL_PWD
    try {
        $env:MYSQL_PWD = $cfg['DB_PASSWORD']
        Invoke-Programa $MysqlDump @(
            "--host=$($cfg['DB_HOST'])", "--port=$($cfg['DB_PORT'])", "--user=$($cfg['DB_USERNAME'])",
            '--single-transaction', '--routines', '--events', '--add-drop-database',
            '--default-character-set=utf8mb4', "--result-file=$fichero",
            '--databases', $cfg['DB_DATABASE']
        ) | Out-Null
    }
    finally { $env:MYSQL_PWD = $anterior }

    $final = Get-Content -LiteralPath $fichero -Tail 5
    if (-not ($final -match 'Dump completed')) { throw "La copia $fichero está incompleta." }

    Write-Bien ('copia guardada: {0} ({1:N1} MB)' -f $fichero, ((Get-Item -LiteralPath $fichero).Length / 1MB))
    $fichero
}

# --- Comprobación final ------------------------------------------------------

# Pide la aplicación al propio servidor, con el puerto y la subcarpeta de APP_URL.
# Devuelve si ha respondido bien.
function Test-Web {
    $url = (Read-DotEnv (Join-Path $script:Laravel '.env'))['APP_URL']
    $local = $url
    try {
        $u = [Uri]$url
        $local = '{0}://127.0.0.1:{1}{2}/' -f $u.Scheme, $u.Port, $u.AbsolutePath.TrimEnd('/')
        $r = Invoke-WebRequest -Uri $local -UseBasicParsing -TimeoutSec 60
        Write-Bien "$local responde $($r.StatusCode)"
        $true
    }
    catch {
        Write-Aviso "La aplicación no responde bien en $local : $($_.Exception.Message)"
        Write-Aviso "Revisar $($script:Laravel)\storage\logs"
        $false
    }
}

# --- Preguntas ---------------------------------------------------------------

function Confirm-Paso([string]$Pregunta, [string]$Palabra = 's') {
    $r = Read-Host "$Pregunta [escribe '$Palabra' para seguir]"
    if ($script:Log) { Add-Content -LiteralPath $script:Log -Value "$Pregunta -> $r" -Encoding UTF8 }
    "$r".Trim() -eq $Palabra
}

# --- Aplicaciones instaladas -------------------------------------------------

# Una aplicación es una carpeta de $Raiz que es un repositorio git con Laravel
# en _laravel. Su nombre es también su dirección: http://<servidor>/<carpeta>.
function Get-Aplicaciones {
    if (-not (Test-Path -LiteralPath $Raiz)) { return @() }
    @(Get-ChildItem -LiteralPath $Raiz -Directory |
        Where-Object { (Test-Path -LiteralPath (Join-Path $_.FullName '.git')) -and (Test-Path -LiteralPath (Join-Path $_.FullName '_laravel\artisan')) } |
        Sort-Object Name |
        ForEach-Object { $_.Name })
}

function Get-EstadoAplicacion([string]$Nombre) {
    $carpeta = Join-Path $Raiz $Nombre
    $commit = ((Invoke-Programa 'git' @('-C', $carpeta, 'rev-parse', '--short', 'HEAD') -Callado -Tolerar).Salida -join '').Trim()
    $estado = if (Test-Path -LiteralPath (Get-FicheroEstado $Nombre)) { 'DESPLIEGUE SIN TERMINAR' }
        elseif (Test-Path -LiteralPath (Join-Path $carpeta '_laravel\storage\framework\down')) { 'EN MANTENIMIENTO' }
        elseif (-not (Test-Path -LiteralPath (Join-Path $carpeta '_laravel\.env'))) { 'falta la .env' }
        elseif (-not (Test-Path -LiteralPath (Join-Path $carpeta '_laravel\vendor\autoload.php'))) { 'falta vendor' }
        else { 'lista' }
    '{0,-8} {1}' -f $commit, $estado
}

# El nombre que se escribe al desplegar: la carpeta, con o sin el prefijo mediterranea_.
function Resolve-Aplicacion([string]$Nombre) {
    $apps = @(Get-Aplicaciones)
    foreach ($candidato in $Nombre, "mediterranea_$Nombre") {
        $encontrada = $apps | Where-Object { $_ -ieq $candidato } | Select-Object -First 1
        if ($encontrada) { return $encontrada }
    }
    $lista = if ($apps.Count) { $apps -join ', ' } else { 'ninguna' }
    throw "No hay ninguna aplicación instalada en $Raiz\$Nombre. Instaladas: $lista"
}

# Solo letras, números, _ y -: el nombre de la carpeta forma parte de la URL.
function Test-NombreCarpeta([string]$Nombre) {
    if ($Nombre -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]*$') {
        throw "Nombre de carpeta no válido: '$Nombre'. Solo letras, números, _ y -, y sin espacios."
    }
    $Nombre
}

function Read-NombreCarpeta {
    Write-Host ''
    Write-Host "La carpeta se crea en $Raiz y su nombre es la dirección de la aplicación:" -ForegroundColor White
    Write-Host '  http://<servidor>/<carpeta>   (solo letras, números, _ y -)'
    while ($true) {
        $r = "$(Read-Host 'Carpeta (Intro para volver)')".Trim()
        if (-not $r) { return '' }
        try { return (Test-NombreCarpeta $r) }
        catch { Write-Host $_.Exception.Message -ForegroundColor Yellow }
    }
}

# Devuelve @{ App; Instalar } o $null para salir.
function Show-Menu {
    while ($true) {
        $apps = @(Get-Aplicaciones)
        Write-Host ''
        Write-Host "MEDITERRANEA - aplicaciones en $Raiz" -ForegroundColor White
        if (-not $apps.Count) { Write-Host '  (no hay ninguna instalada)' -ForegroundColor DarkGray }
        for ($i = 0; $i -lt $apps.Count; $i++) {
            Write-Host ('  {0}. {1,-28} {2}' -f ($i + 1), $apps[$i], (Get-EstadoAplicacion $apps[$i]))
        }
        $instalar = $apps.Count + 1
        Write-Host "  $instalar. instalar una aplicación nueva"
        Write-Host '  0. salir'

        $r = "$(Read-Host 'Opción')".Trim()
        if ($r -eq '0') { return $null }
        if ($r -eq "$instalar") {
            $carpeta = Read-NombreCarpeta
            if ($carpeta) { return @{ App = $carpeta; Instalar = $true } }
            continue
        }
        if ($r -match '^\d+$' -and [int]$r -ge 1 -and [int]$r -le $apps.Count) { return @{ App = $apps[[int]$r - 1]; Instalar = $false } }
        Write-Host 'Opción no válida.' -ForegroundColor Yellow
    }
}

function Write-VueltaAtras {
    Write-Linea ''
    if ($script:EnMarcha) {
        Write-Fallo 'El fallo es posterior a la puesta en marcha: la aplicación ya funciona con el código nuevo.'
        Write-Linea 'Comprobarla en el navegador y revisar el registro.'
        return
    }
    if (-not $script:EnMantenimiento) {
        Write-Fallo 'La aplicación no se ha puesto en mantenimiento: sigue funcionando como antes.'
        return
    }
    Write-Fallo 'LA APLICACIÓN SE QUEDA EN MANTENIMIENTO.'
    Write-Linea 'Si el fallo se puede corregir, vuelve a lanzar el script: continúa donde haga falta.'
    Write-Linea ''
    Write-Linea 'Para volver a la versión anterior (PowerShell):'
    Write-Linea "  cd $($script:Carpeta)"
    Write-Linea "  git reset --hard $($script:CommitAnterior)"
    Write-Linea '  cd _laravel'
    Write-Linea "  & '$Php' '$Composer' install --no-dev --optimize-autoloader"
    if ($script:Volcado -and $script:Migrado) {
        Write-Linea '  # Restaurar la base (se llegaron a lanzar migraciones). Con un usuario con permisos:'
        Write-Linea "  & '$(Join-Path (Split-Path $MysqlDump) 'mysql.exe')' -u root -p -h 127.0.0.1 -P $((Read-DotEnv (Join-Path $script:Laravel '.env'))['DB_PORT']) --default-character-set=utf8mb4 -e `"source $($script:Volcado -replace '\\', '/')`""
    }
    foreach ($c in 'cache:clear', 'config:cache', 'view:cache', 'up') {
        Write-Linea "  & '$Php' artisan $c"
    }
    # Sin esto, el siguiente despliegue creería que este sigue a medias.
    Write-Linea "  Remove-Item '$(Get-FicheroEstado $App)'"
}

function Add-Historial([string]$Nombre, [string]$Resultado) {
    $linea = '{0:yyyy-MM-dd HH:mm:ss}  {1}\{2}  {3,-26} {4}' -f (Get-Date), $env:USERDOMAIN, $env:USERNAME, $Nombre, $Resultado
    Add-Content -LiteralPath (Join-Path $CarpetaLogs 'despliegues.log') -Value $linea -Encoding UTF8
}

# --- Instalación -------------------------------------------------------------

# El ssh-keygen de Git para Windows, el mismo juego de herramientas que usará
# git para conectarse.
function Find-SshKeygen {
    # .Path y no .Source: .Source no existe en PowerShell 4 (Windows Server 2012 R2).
    $git = (Get-Command git).Path
    $base = Split-Path $git
    for ($i = 0; $i -lt 3; $i++) {
        $base = Split-Path $base
        if (-not $base) { break }
        $c = Join-Path $base 'usr\bin\ssh-keygen.exe'
        if (Test-Path -LiteralPath $c) { return $c }
    }
    $s = Get-Command ssh-keygen -ErrorAction SilentlyContinue
    if ($s) { return $s.Path }
    throw 'No encuentro ssh-keygen (viene con Git para Windows).'
}

# Por el puerto 443 (ssh.github.com): el 22 suele estar cerrado hacia fuera.
function Get-SshCommand([string]$Clave) {
    "ssh -i '$($Clave -replace '\\', '/')' -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o HostName=ssh.github.com -p 443"
}

function Read-Repositorio {
    while ($true) {
        $r = "$(Read-Host 'Repositorio en GitHub (propietario/nombre o su URL)')".Trim()
        $r = $r -replace '^(https?://github\.com/|git@github\.com:)', '' -replace '\.git$', '' -replace '/+$', ''
        if ($r -match '^[\w.-]+/[\w.-]+$') { return $r }
        Write-Host 'Escribir propietario/repositorio, por ejemplo Hilts17/MEDITERRANEA_historias.' -ForegroundColor Yellow
    }
}

function Test-AccesoGitHub([string]$Url, [string]$Ssh) {
    $anterior = $env:GIT_SSH_COMMAND
    try {
        $env:GIT_SSH_COMMAND = $Ssh
        $r = Invoke-Programa 'git' @('ls-remote', '--heads', $Url, $Rama) -Callado -Tolerar
    }
    finally { $env:GIT_SSH_COMMAND = $anterior }
    if ($r.Codigo -eq 0 -and ($r.Salida -match "refs/heads/$Rama$")) { return $true }
    if ($r.Codigo -eq 0) { throw "El repositorio no tiene la rama $Rama." }
    $r.Salida | Select-Object -Last 3 | ForEach-Object { Write-Linea "    $_" 'DarkGray' }
    $false
}

function Invoke-Instalacion([string]$Nombre) {

    $script:Carpeta = Join-Path $Raiz $Nombre
    $script:Laravel = Join-Path $script:Carpeta '_laravel'

    Write-Titulo "Comprobaciones ($Nombre)"
    Test-Herramientas
    $keygen = Find-SshKeygen
    Write-Linea "  Carpeta: $($script:Carpeta)"
    Write-Linea "  Dirección: http://<servidor>/$Nombre"

    if (Test-Path -LiteralPath (Join-Path $script:Carpeta '.git')) {
        Write-Bien "ya está clonada en $($script:Carpeta): se salta el clonado"
    }
    else {
        if ((Test-Path -LiteralPath $script:Carpeta) -and (Get-ChildItem -LiteralPath $script:Carpeta -Force | Select-Object -First 1)) {
            throw "$($script:Carpeta) existe, no está vacía y no es un repositorio git. Revisarla."
        }

        Write-Titulo 'Repositorio'
        $repo  = Read-Repositorio
        $url   = "git@github.com:$repo.git"
        $clave = Join-Path $env:USERPROFILE ".ssh\deploy_$Nombre"
        $ssh   = Get-SshCommand $clave

        Write-Titulo 'Clave de despliegue'
        if (Test-Path -LiteralPath $clave) {
            Write-Bien "ya existe $clave"
        }
        else {
            New-Item -ItemType Directory -Force (Split-Path $clave) | Out-Null
            # '""' es la contraseña vacía: PowerShell 5.1 no pasa un '' a los programas.
            Invoke-Programa $keygen @('-q', '-t', 'ed25519', '-N', '""', '-C', "$Nombre@$env:COMPUTERNAME", '-f', $clave) | Out-Null
            Write-Bien "creada $clave"
        }

        while (-not (Test-AccesoGitHub $url $ssh)) {
            $publica = (Get-Content -LiteralPath "$clave.pub" -Raw).Trim()
            $copiada = $false
            try { Set-Clipboard -Value $publica; $copiada = $true } catch {
                # PowerShell 4 no tiene Set-Clipboard: clip.exe viene con Windows.
                try { $publica | clip.exe; $copiada = ($LASTEXITCODE -eq 0) } catch {}
            }

            Write-Linea ''
            Write-Linea 'GitHub todavía no acepta esta clave. Para añadirla:' 'White'
            Write-Linea "  1. Abrir https://github.com/$repo/settings/keys/new"
            Write-Linea "  2. Title: $env:COMPUTERNAME ($Nombre)"
            Write-Linea "  3. Key: esta línea entera$(if ($copiada) { ' (ya está copiada en el portapapeles)' }):"
            Write-Linea "     $publica" 'Cyan'
            Write-Linea '  4. Dejar SIN marcar "Allow write access" y pulsar "Add key".'
            Write-Linea ''
            if ("$(Read-Host 'Pulsa Intro cuando esté añadida (o escribe salir)')".Trim() -eq 'salir') {
                throw 'Instalación interrumpida antes de clonar. Se puede volver a lanzar: la clave se conserva.'
            }
        }
        Write-Bien "acceso a $repo comprobado"

        Write-Titulo 'Clonado'
        New-Item -ItemType Directory -Force $Raiz | Out-Null
        # core.sshCommand queda en la configuración del repositorio: los
        # despliegues usan la misma clave sin configurar nada más.
        Invoke-Programa 'git' @('clone', '--branch', $Rama, '-c', "core.sshCommand=$ssh", $url, $script:Carpeta) | Out-Null
    }

    Write-Titulo 'Dependencias'
    Set-Location -LiteralPath $script:Laravel
    # Sin scripts: todavía no hay .env para arrancar Laravel. El despliegue
    # posterior vuelve a pasar por composer con ellos.
    Invoke-Programa $Php @($Composer, 'install', '--no-dev', '--optimize-autoloader', '--no-scripts', '--no-interaction', '--no-ansi') | Out-Null

    Write-Titulo 'Enlace storage'
    $publico = Join-Path $script:Laravel 'storage\app\public'
    New-Item -ItemType Directory -Force (Join-Path $publico 'users') | Out-Null
    $enlace = Join-Path $script:Carpeta 'storage'
    $item = Get-Item -LiteralPath $enlace -Force -ErrorAction SilentlyContinue
    if (-not $item) {
        # Unión de directorios: no necesita administrador. Con mklink /J y no con
        # New-Item -ItemType Junction, que no existe en PowerShell 4.
        $r = Invoke-Programa 'cmd.exe' @('/c', 'mklink', '/J', $enlace, $publico) -Callado -Tolerar
        if ($r.Codigo -ne 0 -or -not (Test-Path -LiteralPath (Join-Path $enlace 'users'))) {
            throw "No se ha podido crear el enlace $enlace -> $publico (código $($r.Codigo)): $($r.Salida -join ' ')"
        }
        Write-Bien "$enlace -> $publico"
    }
    elseif ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        $destino = "$(@($item.Target)[0])".TrimEnd('\')
        if (-not $destino) {
            # PowerShell 4 no da .Target: se lee de "dir /AL", que muestra «storage [destino]».
            $hoja = [regex]::Escape((Split-Path $enlace -Leaf))
            foreach ($l in @(cmd.exe /c dir /AL $script:Carpeta 2>$null)) {
                if ("$l" -match "\s$hoja \[(.+)\]\s*$") { $destino = $Matches[1].TrimEnd('\') }
            }
        }
        if ($destino -ieq $publico) { Write-Bien "ya existe: $enlace -> $publico" }
        else { Write-Aviso "$enlace ya es un enlace, pero apunta a $destino. Revisarlo." }
    }
    else {
        throw "$enlace existe y es una carpeta normal, no el enlace. Revisarla (DESPLIEGUE.md, 2.4)."
    }

    $commit = ((Invoke-Git @('rev-parse', '--short', 'HEAD') -Callado).Salida -join '').Trim()
    Add-Historial $Nombre "instalada en $commit (falta .env, archivos y despliegue)"

    $antigua = Join-Path $RaizAntigua "$Nombre\_laravel\storage\app\public"
    if (-not (Test-Path -LiteralPath $antigua)) { $antigua = '<storage\app\public de la instalación anterior>' }
    Write-Titulo 'Falta, a mano'
    Write-Linea "  1. Crear $($script:Laravel)\.env a partir de la .env antigua o de .env.example."
    Write-Linea '     Si la app viene de otra instalación, el APP_KEY tiene que ser el mismo (DESPLIEGUE.md, 2.5).'
    Write-Linea '  2. Si la app viene de otra instalación, copiar los archivos subidos (DESPLIEGUE.md, 2.3), en cmd:'
    Write-Linea "     robocopy $antigua $publico /E /XF .gitignore" 'Cyan'
    Write-Linea "  3. Desplegar: $(Join-Path $PSScriptRoot 'desplegar.cmd') $Nombre" 'Cyan'
    Write-Linea '     Comprueba la .env, aplica las migraciones y rehace las cachés.'
}

# --- Despliegue --------------------------------------------------------------

function Invoke-Despliegue([string]$Nombre) {

    $script:Carpeta = Join-Path $Raiz $Nombre
    $script:Laravel = Join-Path $script:Carpeta '_laravel'

    Write-Titulo "Comprobaciones ($Nombre)"

    if (-not (Test-Path -LiteralPath (Join-Path $script:Laravel '.env')))  { throw "Falta $($script:Laravel)\.env (DESPLIEGUE.md, 2.5)." }

    Set-Location -LiteralPath $script:Laravel
    Test-Herramientas
    Test-Instalacion

    $actual = ((Invoke-Git @('rev-parse', '--abbrev-ref', 'HEAD') -Callado).Salida -join '').Trim()
    if ($actual -ne $Rama) { throw "La carpeta está en la rama '$actual' y se despliega '$Rama'." }

    # Los ficheros sin seguimiento no estorban; los modificados sí.
    $cambios = @((Invoke-Git @('status', '--porcelain', '--untracked-files=no') -Callado).Salida | Where-Object { $_ })
    if ($cambios.Count) {
        $cambios | ForEach-Object { Write-Linea "    $_" }
        throw 'Hay ficheros modificados en el servidor. Revisarlos antes de desplegar.'
    }
    Write-Bien 'código sin cambios locales'

    # Un intento anterior que falló deja la aplicación en mantenimiento.
    $previo = $null
    if (Test-Path -LiteralPath (Get-FicheroEstado $Nombre)) {
        $previo = Get-Content -LiteralPath (Get-FicheroEstado $Nombre) -Raw -Encoding UTF8 | ConvertFrom-Json
        $script:CommitAnterior  = $previo.Commit
        $script:Volcado         = $previo.Volcado
        $script:Migrado         = [bool]$previo.Migrado
        $script:EnMantenimiento = Test-Path -LiteralPath (Join-Path $script:Laravel 'storage\framework\down')
        Write-Aviso "Hay un despliegue anterior sin terminar (se partía de $($previo.Commit))."
    }

    # Comprueba de paso que la base de datos responde. Si se está repitiendo un
    # despliegue fallido, puede que artisan no arranque hasta rehacer vendor.
    $pendientesAntes = @()
    try {
        $pendientesAntes = @(Get-MigracionesPendientes)
        Write-Bien 'base de datos accesible'
    }
    catch {
        if (-not $previo) { throw }
        Write-Aviso 'artisan no responde todavía: se intenta continuar.'
    }

    Write-Titulo 'Qué va a entrar'

    Invoke-Git @('fetch', '--quiet', 'origin', $Rama) | Out-Null
    $actualCommit = ((Invoke-Git @('rev-parse', '--short', 'HEAD') -Callado).Salida -join '').Trim()
    if (-not $previo) { $script:CommitAnterior = $actualCommit }

    $propios = @((Invoke-Git @('log', '--oneline', "origin/$Rama..HEAD") -Callado).Salida | Where-Object { $_ })
    if ($propios.Count) {
        $propios | ForEach-Object { Write-Linea "    $_" }
        throw 'El servidor tiene commits que no están en GitHub. Revisarlos antes de desplegar.'
    }

    $entrantes = @((Invoke-Git @('log', '--oneline', "HEAD..origin/$Rama") -Callado).Salida | Where-Object { $_ })
    if ($entrantes.Count) {
        Write-Linea "  $($entrantes.Count) commit(s) nuevos sobre ${actualCommit}:"
        $entrantes | ForEach-Object { Write-Linea "    $_" }

        $migraciones = @((Invoke-Git @('diff', '--name-status', "HEAD..origin/$Rama", '--', '_laravel/database/migrations') -Callado).Salida | Where-Object { $_ })
        if ($migraciones.Count) {
            Write-Linea ''
            Write-Aviso 'TRAE CAMBIOS EN LAS MIGRACIONES (A = nueva, M = modificada, D = borrada):'
            $migraciones | ForEach-Object { Write-Linea "    $_" 'Yellow' }
        }

        $dependencias = @((Invoke-Git @('diff', '--name-only', "HEAD..origin/$Rama", '--', '_laravel/composer.lock') -Callado).Salida | Where-Object { $_ })
        if ($dependencias.Count) { Write-Linea '  Cambian las dependencias (composer.lock).' }

        $plantilla = @((Invoke-Git @('diff', "HEAD..origin/$Rama", '--', '_laravel/.env.example') -Callado).Salida | Where-Object { $_ -match '^[+-][A-Z0-9_]+=' })
        if ($plantilla.Count) {
            Write-Aviso 'Ha cambiado .env.example. Revisar si hay que tocar la .env:'
            $plantilla | ForEach-Object { Write-Linea "    $_" 'Yellow' }
        }
    }
    else {
        Write-Linea "  No hay commits nuevos en origin/$Rama (versión actual: $actualCommit)."
    }

    if ($pendientesAntes.Count) {
        Write-Linea ''
        Write-Aviso 'Hay migraciones ya descargadas y sin aplicar:'
        $pendientesAntes | ForEach-Object { Write-Linea "    $_" 'Yellow' }
    }

    if ($Ensayo) {
        Write-Linea ''
        Write-Bien 'ENSAYO: no se ha modificado la aplicación ni la base de datos.'
        return
    }

    Write-Linea ''
    $pregunta = "¿Desplegar $Nombre ahora? La aplicación quedará unos minutos en mantenimiento"
    if (-not $entrantes.Count) { $pregunta = "¿Rehacer el despliegue de $Nombre (dependencias, migraciones pendientes y cachés)?" }
    if (-not (Confirm-Paso $pregunta)) { Write-Linea '  Cancelado: no se ha tocado nada.'; return }

    Write-Titulo 'Mantenimiento'
    Save-Estado $Nombre
    if ($script:EnMantenimiento) {
        Write-Bien 'ya estaba en mantenimiento'
    }
    else {
        # Con --render la página se genera ahora y se sirve sin cargar vendor.
        Invoke-Artisan @('down', '--render=errors::503', '--retry=60') | Out-Null
        $script:EnMantenimiento = $true
    }

    Write-Titulo 'Código'
    # Las cachés antiguas no deben mezclarse con el código nuevo.
    foreach ($c in 'config:clear', 'route:clear', 'view:clear') { Invoke-Artisan @($c) -Tolerar:([bool]$previo) | Out-Null }
    if ($entrantes.Count) { Invoke-Git @('merge', '--ff-only', "origin/$Rama") | Out-Null }

    Write-Titulo 'Dependencias'
    Invoke-Programa $Php @($Composer, 'install', '--no-dev', '--optimize-autoloader', '--no-interaction', '--no-ansi') | Out-Null

    Write-Titulo 'Migraciones'
    $pendientes = @(Get-MigracionesPendientes)
    if ($pendientes.Count) {
        Write-Aviso "Migraciones pendientes en ${Nombre}:"
        $pendientes | ForEach-Object { Write-Linea "    $_" 'Yellow' }
        Write-Linea '  SQL que se va a ejecutar:'
        Invoke-Artisan @('migrate', '--pretend', '--force') -Tolerar | Out-Null

        $copia = Backup-BaseDatos $Nombre
        # Si ya se había intentado migrar, vale la copia de antes de aquel intento.
        if (-not $script:Migrado) { $script:Volcado = $copia }
        Save-Estado $Nombre

        if (-not (Confirm-Paso '¿Ejecutar las migraciones?' 'migrar')) {
            throw 'Migraciones no confirmadas. El código ya es el nuevo y la base no.'
        }
        $script:Migrado = $true
        Save-Estado $Nombre
        Invoke-Artisan @('migrate', '--force') | Out-Null
    }
    else {
        Write-Bien 'no hay migraciones pendientes'
    }

    Write-Titulo 'Cachés'
    # Sin route:cache: con la caché de rutas, Laravel responde 405 a la raíz de una app en
    # subcarpeta (http://servidor/clin/). Lo hace la coincidencia compilada de rutas al quitar la barra final.
    # Un clon recién hecho no trae storage\framework\cache\data (no está en el repo)
    # y sin ella cache:clear falla con "Make sure you have the appropriate permissions".
    New-Item -ItemType Directory -Force (Join-Path $script:Laravel 'storage\framework\cache\data') | Out-Null
    foreach ($c in 'cache:clear', 'config:cache', 'view:cache') { Invoke-Artisan @($c) | Out-Null }

    Write-Titulo 'Puesta en marcha'
    Invoke-Artisan @('up') | Out-Null
    $script:EnMantenimiento = $false
    $script:EnMarcha = $true
    Remove-Item -LiteralPath (Get-FicheroEstado $Nombre)
    $webBien = Test-Web

    $nuevo = ((Invoke-Git @('rev-parse', '--short', 'HEAD') -Callado).Salida -join '').Trim()
    $resultado = "$($script:CommitAnterior) -> $nuevo  ok"
    if ($script:Migrado) { $resultado += ', con migraciones' }
    if (-not $webBien)   { $resultado += ', PERO LA WEB NO RESPONDE BIEN' }
    Add-Historial $Nombre $resultado

    Write-Titulo 'Hecho'
    Write-Bien "$Nombre desplegada: $($script:CommitAnterior) -> $nuevo"
    if (-not $webBien) { Write-Aviso 'La aplicación está en marcha pero la comprobación web ha fallado: revisarla ya.' }
}

# --- Principal ---------------------------------------------------------------

$directorioInicial = Get-Location
$codigoSalida = 0
$modoInstalar = [bool]$Instalar
try {
    $raizCompleta = [IO.Path]::GetFullPath($Raiz).TrimEnd('\') + '\'
    if (($PSScriptRoot.TrimEnd('\') + '\').StartsWith($raizCompleta, [StringComparison]::OrdinalIgnoreCase)) {
        throw "El script no puede estar dentro de $Raiz, que es lo que publica Apache. Moverlo, por ejemplo, a C:\mediterranea_despliegue"
    }

    if ($modoInstalar -and $Ensayo) { throw 'El ensayo es solo para desplegar.' }

    if ($App) {
        $App = if ($modoInstalar) { Test-NombreCarpeta $App } else { Resolve-Aplicacion $App }
    }
    elseif ($modoInstalar) {
        $App = Read-NombreCarpeta
    }
    else {
        $seleccion = Show-Menu
        if ($seleccion) { $App = $seleccion.App; $modoInstalar = $seleccion.Instalar }
    }

    if ($App) {
        New-Item -ItemType Directory -Force $CarpetaLogs | Out-Null
        Lock-Aplicacion $App
        $sufijo = if ($modoInstalar) { '-instalar' } elseif ($Ensayo) { '-ensayo' } else { '' }
        $script:Log = Join-Path $CarpetaLogs ('{0:yyyyMMdd-HHmmss}-{1}{2}.log' -f (Get-Date), $App, $sufijo)

        if ($modoInstalar) { Invoke-Instalacion $App } else { Invoke-Despliegue $App }

        Write-Linea ''
        Write-Linea "Registro: $($script:Log)"
    }
}
catch {
    $codigoSalida = 1
    Write-Linea ''
    Write-Fallo "ERROR: $($_.Exception.Message)"
    if ($modoInstalar -and $script:Carpeta) {
        Write-Linea 'Se puede volver a lanzar la instalación: salta lo que ya esté hecho.'
    }
    elseif ($script:CommitAnterior) {
        Write-VueltaAtras
        if ($script:EnMantenimiento) { Add-Historial $App "desde $($script:CommitAnterior)  FALLO: $($_.Exception.Message)" }
    }
    if ($script:Log) { Write-Linea ''; Write-Linea "Registro: $($script:Log)" }
}
finally {
    if ($script:Bloqueo) { $script:Bloqueo.Dispose() }
    Set-Location $directorioInicial
}
exit $codigoSalida
