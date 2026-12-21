# MEDITERRÁNEA: despliegue

Documentación de las dos aplicaciones Laravel de MEDITERRÁNEA (historias e intervenciones) y de su paso de Laravel 5.5 a Laravel 12.

| Fichero | Qué es |
|---|---|
| `REVISION.md` | Revisión del código de las dos apps antes del paso a Laravel 12 (diciembre de 2026): hallazgos de datos clínicos, funcionalidad, seguridad y despliegue (F1, S1, D1...), qué se corrigió y en qué commit, pruebas (sección 5) y pasos del despliegue (sección 6) |
| `DESPLIEGUE.md` | Paso a XAMPP 8.4 y Laravel 12, a partir del de Belladona (desplegado el 19/12/2026), pendientes, mejoras previstas e instalación de `stock` |
| `REVISION-stock.md` | Revisión del código de `stock` (19/12/2026), antes de instalarla: hallazgos S, F y D, lo revisado sin fallos y orden propuesto |
| `desplegar.ps1` | El script de despliegue de Belladona con los nombres de aquí (18/12/2026): instala las apps clonando de GitHub y las despliega con copia de la base antes de migrar. Va en `C:\mediterranea_despliegue`, **fuera** de `C:\mediterranea` |
| `desplegar.cmd` | Lanzador para doble clic. Admite los mismos parámetros que el `.ps1` |

## Las apps

| App | Base de datos | Repositorio |
|---|---|---|
| historias (**H**) | `historias` | `Hilts17/MEDITERRANEA_historias` |
| intervenciones (**I**) | `intervenciones` | `Hilts17/MEDITERRANEA_intervenciones` |
| stock | `stock` | `Hilts17/MEDITERRANEA_stock`. App nueva de almacén, **instalada el 21/12/2026** (falta el inventario inicial): pasos en `DESPLIEGUE.md`, *Instalar `stock` (app nueva)* |

Se despliega siempre la rama `main` de cada repositorio.

## El servidor (pendiente de confirmar)

Lo que se sabe sale de los volcados de la base de datos, no del servidor:

- Windows con XAMPP: PHP 7.4.1 y MariaDB 10.4.11. Intranet por IP, cada app en su subcarpeta.
- **Producción sigue en Laravel 5.5.** Lo corregido en los repositorios no llega a la clínica hasta desplegar.
- Laravel 12 necesita PHP 8.2 o superior. Lo que hay que confirmar en el servidor está marcado con ❓ en la sección 6 de `REVISION.md`.

Las contraseñas (MariaDB, `APP_KEY`...) **no están en este repositorio**: están en la `.env` de cada app en el servidor (`_laravel\.env`).

## Reglas que no hay que saltarse

- **El `APP_KEY` de intervenciones no se cambia nunca:** con ella están cifrados el nombre, el DNI, el teléfono y demás datos de las pacientes. Sin ella no se pueden recuperar.
- **Las dos apps tienen que tener siempre la configuración cacheada** (`php artisan config:cache`). Comparten el proceso de Apache y, sin ella, una app puede leer la base de datos de la otra. Ya pasó en Belladona.
- **No usar `php artisan route:cache`:** con la app en subcarpeta, la raíz responde 405. Se arregla con `route:clear`.
- **No usar `migrate:rollback`:** borra la auditoría.
- **No cambiar código a mano en el servidor.** Los arreglos se hacen en el repositorio y se despliegan.
- **Nada de `.sql` ni copias dentro de la carpeta que publica Apache.**

## Historia

Hilts17 migró las dos apps de Laravel 5.5 a Laravel 12 entre el 27/11 y el 02/12/2026. La revisión empezó el 15/12/2026, siguiendo la de Belladona y Ginecenter, y cada punto se comprobó en este código.

`REVISION.md` describe en detalle fallos de seguridad de las apps, y alguno sigue abierto. **Este repositorio tiene que seguir siendo privado.** Los volcados que cita como «fuera de los repos» (`historias.sql`, `intervenciones.sql`) no están aquí: tienen datos reales de pacientes.
