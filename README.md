# MEDITERRÁNEA (Valencia y Castellón): despliegue

Documentación de las aplicaciones Laravel de MEDITERRÁNEA (historias, intervenciones y stock) y de su paso de Laravel 5.5 a Laravel 12, en sus **dos clínicas: Valencia y Castellón**. Las dos usan los mismos repositorios y tienen que ser iguales en datos y en operativa; Valencia es la referencia. Lo que cambia es el servidor, la `.env` y los datos.

| Fichero | Qué es |
|---|---|
| `REVISION.md` | Revisión del código de las dos apps antes del paso a Laravel 12 (diciembre de 2026): hallazgos de datos clínicos, funcionalidad, seguridad y despliegue (F1, S1, D1...), qué se corrigió y en qué commit, pruebas (sección 5) y pasos del despliegue (sección 6) |
| `DESPLIEGUE.md` | **Valencia.** Paso a XAMPP 8.4 y Laravel 12, a partir del de Belladona (desplegado el 19/12/2026), pendientes, mejoras previstas e instalación de `stock` |
| `DESPLIEGUE-castellon.md` | **Castellón.** Qué se hizo el 23/12/2026, lo propio de ese servidor, pendientes, instalación de `stock` allí y vuelta atrás |
| `REVISION-stock.md` | Revisión del código de `stock` (19/12/2026), antes de instalarla: hallazgos S, F y D, lo revisado sin fallos y orden propuesto |
| `desplegar.ps1` | El script de despliegue de Belladona con los nombres de aquí (18/12/2026): instala las apps clonando de GitHub y las despliega con copia de la base antes de migrar. Va en `C:\mediterranea_despliegue`, **fuera** de `C:\mediterranea` |
| `desplegar.cmd` | Lanzador para doble clic. Admite los mismos parámetros que el `.ps1` |

## Las apps

| App | Base de datos | Repositorio |
|---|---|---|
| historias (**H**) | `historias` | `Hilts17/MEDITERRANEA_historias` |
| intervenciones (**I**) | `intervenciones` | `Hilts17/MEDITERRANEA_intervenciones` |
| stock | `stock` | `Hilts17/MEDITERRANEA_stock`. App nueva de almacén, **instalada en Valencia el 21/12/2026** (falta el inventario inicial); en Castellón, sin instalar: pasos en `DESPLIEGUE.md`, *Instalar `stock` (app nueva)* |

Se despliega siempre la rama `main` de cada repositorio.

## Los dos servidores

**Antes de seguir un paso o pegar un comando, mirar de qué clínica es.**

| | Valencia | Castellón |
|---|---|---|
| Estado | Desplegada el 19/12/2026 | Historias e intervenciones desplegadas el 23/12/2026. **Falta `stock`** |
| Máquina | Windows Server 2022, PowerShell 5.1 | Windows 11 Pro, PowerShell 5.1 |
| Dirección | `http://172.26.0.200/<app>` | `http://192.168.1.200/<app>` |
| Usuario de Windows | `Administrador` | `medit`, con PowerShell como administrador |
| Usuario de la base en las `.env` | `root` | `UserMedCastellon`, solo con permisos sobre las bases de las apps |
| `APP_KEY` | La suya | La suya, de la instalación antigua de Castellón. **No se intercambian** |
| Uso de historias | Agenda y consultas | Casi solo agenda |

Igual en los dos:

| | |
|---|---|
| XAMPP | `C:\xampp84` (PHP 8.4.28, MariaDB 10.11.19, Apache 2.4.71). Servicios `Apache2.4` y `mysql`, automáticos |
| Puertos | Apache **80**, MariaDB **3306** (solo en `127.0.0.1`) |
| Apps | `C:\mediterranea\<carpeta>`, clones de GitHub. Apache publica `C:\mediterranea` |
| Script | `C:\mediterranea_despliegue`, solo para administradores. **El mismo fichero en los dos:** si se mejora, copiarlo a ambos |
| XAMPP antiguo | `C:\xampp` (PHP 7.4). Parado, se guarda como vuelta atrás. No arrancarlo |

Las contraseñas (MariaDB, `APP_KEY`...) **no están en este repositorio**: están en la `.env` de cada app en su servidor (`C:\mediterranea\<app>\_laravel\.env`).

## Reglas que no hay que saltarse

- **Un cambio en `main` llega a las dos clínicas.** Tiene que valer para las dos, sobre todo las migraciones. Nada de ciudades, teléfonos ni direcciones escritos en el código: van en los ajustes.
- **El `APP_KEY` de intervenciones no se cambia nunca:** con ella están cifrados el nombre, el DNI, el teléfono y demás datos de las pacientes. Sin ella no se pueden recuperar.
- **Las dos apps tienen que tener siempre la configuración cacheada** (`php artisan config:cache`). Comparten el proceso de Apache y, sin ella, una app puede leer la base de datos de la otra. Ya pasó en Belladona.
- **No usar `php artisan route:cache`:** con la app en subcarpeta, la raíz responde 405. Se arregla con `route:clear`.
- **No usar `migrate:rollback`:** borra la auditoría.
- **No cambiar código a mano en el servidor.** Los arreglos se hacen en el repositorio y se despliegan.
- **Nada de `.sql` ni copias dentro de la carpeta que publica Apache.**

## Historia

Hilts17 migró las dos apps de Laravel 5.5 a Laravel 12 entre el 27/11 y el 02/12/2026. La revisión empezó el 15/12/2026, siguiendo la de Belladona y Ginecenter, y cada punto se comprobó en este código.

`REVISION.md` describe en detalle fallos de seguridad de las apps, y alguno sigue abierto. **Este repositorio tiene que seguir siendo privado.** Los volcados que cita como «fuera de los repos» (`historias.sql`, `intervenciones.sql`) no están aquí: tienen datos reales de pacientes.
