# Capítulo 1 · La laptop vieja: ¿sirve todavía?

🌐 **Español** · [English](../en/01-old-laptop.md) · [← Índice](../../README.md)

> **En este capítulo:** una laptop de 2010 (Celeron de 2 núcleos, 2 GB de RAM, disco mecánico de 320 GB y **sin batería**) pasa de estar olvidada en un cajón a ser un servidor que trabaja 24/7 con la tapa cerrada.
> **Tiempo:** ~1 hora, más la prueba larga del disco (de 1 a 2 horas, que corre sola).
> **Riesgo:** bajo. El paso 1 solo lee. Los pasos 2 a 4 cambian un archivo cada uno, y cada uno trae su vuelta atrás.

<p align="center"><img src="../img/01-laptop-tapa.jpg" width="420" alt="La laptop Presario trabajando con la tapa calzada casi cerrada, encima de la otra PC"></p>
<p align="center"><sub>La laptop trabajando, con la tapa calzada (el porqué, en el paso 3).</sub></p>

<details>
<summary>📖 Palabras que vas a ver en este capítulo (ábreme si alguna te suena rara)</summary>

| Palabra | Qué es, en simple |
|---|---|
| **Servidor** | Una computadora que trabaja para otras, todo el día, sin que nadie la esté usando |
| **SSH** | Manejar la laptop desde otra computadora, escribiendo comandos, como un control remoto |
| **SMART** | El "historial médico" que cada disco guarda de sí mismo: horas de uso, errores, temperatura |
| **Sector** | El pedacito más chico del disco donde se guardan datos. Un sector "pendiente" es uno que no se pudo leer |
| **Cabezal** | La aguja que lee el disco, como la de un tocadiscos. Cuando el disco descansa, la "estaciona" |
| **APM** | El ahorro de energía del disco: cuánto debe descansar |
| **`sudo`** | "Hazlo como administrador". Te pide tu contraseña |

</details>

## 🤔 Por qué

Una laptop vieja es como un **auto que estuvo años en la cochera**. Puede servir perfectamente para ir y volver todos los días, pero antes de confiarle un viaje largo le revisas las llantas, el aceite y la batería. Aquí es igual: antes de ponerla a trabajar día y noche, se mide **con datos** si aguanta, en lugar de suponerlo.

Y ojo con lo que se le encarga. Este equipo **no** va a correr bases de datos ni contenedores. Su trabajo es liviano y constante: el DNS de la casa (con bloqueo de publicidad), recibir respaldos y vigilar a los demás equipos. Para eso, 2 GB sobran: en reposo usa **~500 MiB**.

## 🧰 Lo que necesitas

- [ ] La laptop con **Debian 13 sin escritorio** y acceso por SSH (la instalación mínima: solo "servidor SSH" y "utilidades estándar").
- [ ] Un cable de red. El Wi-Fi de una laptop vieja es lento y se corta; el cable no.
- [ ] `smartmontools`, para leer la salud del disco:
  ```bash
  sudo apt install --no-install-recommends smartmontools
  ```
  > 💡 `--no-install-recommends` evita que `apt` traiga paquetes "recomendados". Sin esa opción, otra instalación de este mismo servidor metió **111 paquetes gráficos** que no hacían falta.
- [ ] Este repo, **leído antes de correrlo**: `git clone` y abre `scripts/old-laptop.sh` en tu editor. Son ~300 líneas comentadas. Nada de `curl | bash`.

---

## Paso 1 · El chequeo (solo lectura)

```bash
cd homelab
sudo ./scripts/old-laptop.sh --check
```

Sin `--apply`, el script **no cambia nada**: solo lee y te dice qué encontró. Así salió en esta laptop el día de la auditoría *(ese día el script todavía no existía: esta salida se armó con los valores reales que se midieron a mano; la salida real del script, un mes después, está al final del capítulo)*:

```text
Machine
  • Model: Presario CQ42 Notebook PC
  🟡 CPU level: x86-64-v1 only. Check every program/image before installing it (many need v2).
  ✅ RAM: 1876 MiB

Power
  🔴 BAT0: 0% and 'Not charging'. Probably dead: consider removing it (old lithium cells can swell).

Lid
  🟡 Closing the lid may suspend the machine. Fix: sudo ./scripts/old-laptop.sh --apply lid

Disks
  • /dev/sda: spinning disk (HDD)
  •     PASSED
  •     Power-on hours: 8396
  🔴    Bad sectors: reallocated=0 pending=1 offline=0. Never the ONLY copy of anything.
  •     Head load cycles: 923601 (measure the rate: see the guide, step 4)
  •     APM: 128 (minimum power consumption without standby)
```

**Cómo leerlo:**

| Línea | Qué significa | Qué hacer |
|---|---|---|
| `CPU level: x86-64-v1` | La CPU no tiene instrucciones como SSE4.2 o POPCNT. Hay programas y contenedores que hoy se compilan para **v2 o más** y aquí ni arrancan | Antes de instalar algo, busca si pide x86-64-v2 |
| `BAT0: 0% · Not charging` | La batería está muerta: nunca carga | Paso 2 |
| `Closing the lid may suspend` | Si cierras la tapa, el servidor se duerme | Paso 3 |
| `PASSED` | El disco dice que está bien… pero es su propia opinión | Mira las dos líneas siguientes |
| `pending=1` | Un sector que el disco no pudo leer y que espera reemplazo | **Nunca** guardes aquí la única copia de nada. Paso 5 (opcional) |
| `Power-on hours: 8396` | Horas que estuvo **encendido** en toda su vida | Compáralo con su edad (mira abajo) |
| `Head load cycles: 923601` | Veces que el cabezal se "estacionó". Es un desgaste mecánico | Paso 4 |

> 💡 **Viejo no es lo mismo que gastado.** Este disco tenía **16 años**, pero solo **8396 horas encendido**: unos **350 días** en toda su vida. Pasó la mayor parte del tiempo guardado. Por eso vale la pena medir: la edad asusta, pero lo que dice si un disco aguanta son las horas, los sectores malos y los ciclos del cabezal.

✅ **Comprobar:** el chequeo termina sin errores y sabes cuáles de las líneas tienes en 🟡 o 🔴.
↩️ **Deshacer:** nada que deshacer: solo leyó.

---

## Paso 2 · Sin batería

Una batería de litio vieja y muerta **no sirve de respaldo** y, peor, **se puede hinchar**. Si el chequeo dice `0%` y `Not charging`, apaga la laptop, desconéctala y saca la batería.

| | |
|---|---|
| <img src="../img/01-hueco-bateria.jpg" alt="El hueco vacío de la batería en la base de la laptop"> | <img src="../img/01-sin-bateria-encendida.jpg" alt="La laptop sin batería, enchufada y con la luz azul de encendido"> |
| El hueco de la batería, vacío | Sin batería, enchufada y encendida (la luz azul) |

<sub>Las etiquetas con el número de serie están tapadas a propósito.</sub>

La consecuencia, que hay que aprender de memoria: **sin batería, desenchufar es cortarle la luz**. En la primera semana de este servidor hubo **4 apagados en seco**. No fueron fallas: lo desenchufaban para moverlo.

```bash
sudo poweroff     # SIEMPRE antes de desenchufarla
```

✅ **Comprobar:** después de un reinicio, `last -x reboot shutdown | head` muestra un `shutdown` antes de cada `reboot`. Si aparece `crash`, se apagó en seco.
↩️ **Deshacer:** volver a poner la batería (si no está hinchada).

> 🔋 **Lo que falta:** un apagón sigue siendo un apagado en seco. El arreglo de verdad es un UPS con NUT, que avisa al servidor para que se apague solo. Está en [Lo que me falta](../../README.md#-lo-que-me-falta).

---

## Paso 3 · Trabajar con la tapa cerrada

Por defecto, al cerrar la tapa la laptop se suspende, y un servidor dormido no sirve. `systemd-logind` decide qué pasa con la tapa; se le dice que la ignore:

```bash
sudo ./scripts/old-laptop.sh --apply lid
```

El script **te muestra el archivo antes de escribirlo** y te pregunta. Crea `/etc/systemd/logind.conf.d/lid.conf`:

```ini
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
```

> 💡 **¿Por qué una carpeta `.conf.d` y no el archivo principal?** Porque una actualización puede reemplazar `/etc/systemd/logind.conf`, pero no toca los archivos de la carpeta `logind.conf.d/`. Es como poner tu nota en un post-it encima del manual, en vez de escribir sobre el manual.

✅ **Comprobar:** cierra la tapa, espera un minuto y entra por SSH desde otro equipo. Si entras, quedó.
↩️ **Deshacer:** `sudo rm /etc/systemd/logind.conf.d/lid.conf && sudo systemctl restart systemd-logind`

<details>
<summary>🌡️ El truco del imán (tapa cerrada = más calor)</summary>

Con la tapa cerrada, la laptop respira peor. El historial SMART de este disco mostraba que alguna vez pasó su límite de temperatura (estimado: ~67 °C).

La solución salió gratis: la laptop no sabe el ángulo de la tapa, solo si un **imán** está cerca del sensor. Calzando la tapa **casi cerrada**, justo donde el imán ya apaga la pantalla, se apaga la luz (menos calor) y el aire sigue entrando.

```bash
sudo smartctl -A /dev/sda | grep -i temp     # la temperatura del disco, ahora
```

Con la tapa calzada, este disco trabaja entre 44 y 46 °C.
</details>

---

## Paso 4 · Que el disco no se gaste solo

Los discos de laptop **estacionan el cabezal** cuando quedan quietos unos segundos, para ahorrar batería. En una laptop que viaja tiene sentido. En un servidor que escribe un registro cada pocos segundos, el cabezal entra y sale **sin parar**.

**Mídelo antes de cambiar nada** (tarda 60 segundos y solo lee):

```bash
sudo ./scripts/old-laptop.sh --measure /dev/sda
```

En este disco salieron **6 ciclos en 60 s**: unos **8300 por día**, casi **3 millones al año**. Ya llevaba **980 000**. (Los fabricantes suelen hablar de cientos de miles en toda la vida del disco.)

La causa es el **APM** (la gestión de energía del disco), que venía en **128**. Con **254** el disco prioriza el rendimiento y deja de estacionar el cabezal. El disco olvida ese valor al apagarse, así que el script crea un servicio que lo vuelve a poner en cada arranque:

```bash
ls -l /dev/disk/by-id/ | grep -v part      # el nombre estable de tu disco
sudo ./scripts/old-laptop.sh --apply apm /dev/disk/by-id/ata-TU_DISCO
```

> 💡 **¿Por qué `/dev/disk/by-id/…` y no `/dev/sda`?** Porque `sda` puede cambiar de nombre si conectas una USB al arrancar. El nombre `by-id` lleva el modelo y el número de serie: siempre apunta al mismo disco. El script no acepta otra cosa.

✅ **Comprobar:**
- `sudo smartctl -g apm /dev/sda` → debe decir `254`;
- vuelve a medir con `--measure`: **0 ciclos en 60 s**. Aquí, en las 16 horas siguientes, el contador no se movió (980 511), cuando con 128 habría sumado ~5500;
- después del próximo reinicio, el APM sigue en `254`.

↩️ **Deshacer:**
```bash
sudo systemctl disable --now disk-apm.service
sudo rm /etc/systemd/system/disk-apm.service
sudo smartctl -s apm,128 /dev/disk/by-id/ata-TU_DISCO
```

> ⚠️ No todos los discos respetan el APM. Por eso se mide antes y después: si el número no baja, deshazlo.

---

## Paso 5 (opcional) · Revisar el disco entero

`PASSED` no basta. La **prueba larga** lee la superficie entera del disco; corre dentro del propio disco y el servidor sigue funcionando:

```bash
sudo smartctl -t long /dev/sda           # dice cuánto va a tardar (aquí, ~95 min)
sudo smartctl -l selftest /dev/sda       # al terminar: debe decir "Completed without error"
```

✅ **Comprobar:** `Completed without error` y, en `smartctl -A`, los atributos **5, 197 y 198 en 0**.
↩️ **Deshacer:** nada que deshacer: solo lee.

<details>
<summary>🩹 Caso real: la prueba larga se cortaba siempre al 10 %</summary>

En esta laptop, las dos primeras pruebas largas terminaron en `read failure` con **90 % restante**, y siempre en el **mismo sector**: el que SMART marcaba como pendiente. O sea, **el 90 % del disco nunca se había revisado**.

Un sector pendiente se arregla **escribiendo** en él: el disco lo prueba de nuevo y, si de verdad está malo, lo cambia por uno de repuesto. Pero escribir a ciegas en un disco con datos es peligroso: si ese sector es parte de un archivo, lo destruyes. Así que primero se averiguó, **solo leyendo**, si alguien lo usaba:

1. Se pasa el número de sector del disco a número de bloque del sistema de archivos (dónde empieza la partición y el tamaño de bloque, con `fdisk -l` y `tune2fs -l`).
2. `debugfs -R "icheck BLOQUE"` → `<block not found>`: **ningún archivo** lo usa.
3. `debugfs -R "testb BLOQUE"` → `not in use`: tampoco es parte interna del sistema de archivos.

Recién entonces se reescribió **ese único sector**, con un comando que solo escribía si se cumplían tres seguros **en ese mismo instante**: la cuenta da el bloque esperado, el sector **sigue sin poder leerse** y el bloque **sigue libre**.

Resultado: pendientes **0**, reasignados **0**, y la primera prueba larga **completa y sin error** de la vida de este disco.

> ⚠️ No hay comando para copiar aquí a propósito: una escritura cruda en el disco equivocado o en el sector equivocado borra datos. Si te pasa, lee la [guía de sectores malos de smartmontools](https://www.smartmontools.org/wiki/BadBlockHowto) y haz tus propias cuentas dos veces.
</details>

---

## 📊 Un mes después

La misma laptop, el 9 de diciembre, ahora sí con el script de verdad:

```text
old-laptop.sh --check (read-only: nothing is changed)

Machine
  • Model: Presario CQ42 Notebook PC
  • CPU: Celeron(R) Dual-Core CPU       T3500  @ 2.10GHz
  🟡 CPU level: x86-64-v1 only. Check every program/image before installing it (many need v2).
  ✅ RAM: 1905 MiB

Power
  🟡 No battery. Unplugging = instant power cut: always 'sudo poweroff' first.

Lid
  ✅ Closing the lid does nothing (HandleLidSwitch=ignore).

Disks
  • /dev/sda: spinning disk (HDD)
  •     PASSED
  •     Power-on hours: 9227
  ✅     Bad sectors: none (reallocated, pending and offline-uncorrectable are 0)
  •     Head load cycles: 980511 (measure the rate: see the guide, step 4)
  •     APM: 254 (maximum performance)
```

| Antes (31-oct) | Ahora (9-dic) |
|---|---|
| 🔴 Batería muerta | 🟡 Sin batería (el aviso queda para que no se olvide) |
| 🟡 La tapa la dormía | ✅ La tapa no hace nada |
| 🔴 1 sector pendiente | ✅ 0 (paso 5) |
| APM 128 | APM 254 (paso 4) |
| 980 511 ciclos el 8-nov | **980 511**: el mismo número, **666 horas después**. Con el APM viejo habrían sido ~230 000 más |

---

## ✅ Al final de este capítulo

- [ ] Sabes qué tan vieja es tu CPU y qué programas no le van a correr.
- [ ] La batería muerta está fuera, y apagas con `sudo poweroff` antes de desenchufar.
- [ ] El servidor trabaja con la tapa cerrada (o calzada).
- [ ] El cabezal del disco ya no se estaciona cada pocos segundos, y eso sobrevive a un reinicio.
- [ ] El disco pasó la prueba larga, o ya sabes que **no** puede tener la única copia de nada.

## 🧠 Lo que aprendí

- **"PASSED" es la opinión del disco sobre sí mismo.** Los números (5, 197, 198, 193) y una prueba larga dicen más.
- **Medir antes de cambiar:** 60 segundos de medición mostraron un desgaste de 3 millones de ciclos al año que nadie había notado.
- **El equipo viejo cambia de rol, no se jubila:** este disco ya no guarda nada único. Recibe copias que también viven en otros dos lugares (capítulo 8).

**Siguiente →** [Capítulo 2 · Cerrar las puertas: SSH solo con llave, cortafuegos y actualizaciones](02-cerrar-las-puertas.md)
