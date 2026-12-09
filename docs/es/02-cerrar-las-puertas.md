# Capítulo 2 · Cerrar las puertas

🌐 **Español** · [English](../en/02-closing-the-doors.md) · [← Índice](../../README.md) · [← Capítulo 1](01-laptop-vieja.md)

> **En este capítulo:** la laptop vieja deja de aceptar contraseñas por la red, solo deja entrar a **tu** llave, cierra todos los puertos que no usas y se pone sola los parches de seguridad.
> **Tiempo:** ~1 hora.
> **Riesgo:** **medio**. Un error con SSH o con el cortafuegos te puede dejar afuera de tu propio servidor. Por eso este capítulo se hace **a mano, paso a paso**, y siempre con una salida de emergencia.

<details>
<summary>📖 Palabras que vas a ver en este capítulo</summary>

| Palabra | Qué es, en simple |
|---|---|
| **Llave SSH** | Un par de archivos: uno **privado**, que nunca sale de tu computadora, y uno **público**, que le das al servidor. Es como una cerradura que solo abre tu llave, y nadie puede "adivinarla" |
| **Puerto** | Una puerta numerada del servidor. SSH usa la 22; el DNS, la 53 |
| **Cortafuegos** (`ufw`) | El portero: decide quién puede tocar cada puerta |
| **Red local** | Los equipos conectados a tu router (en casa). Se escribe como `192.168.X.0/24`, donde la `X` es el número de tu red |
| **`root`** | El usuario que puede hacer **todo**. Por eso es al que más atacan |

</details>

## 🤔 Por qué

Piensa en el servidor como **tu casa**. En el capítulo 1 revisaste que no se cae a pedazos. Ahora toca **cerrar las puertas**:

- **La puerta principal (SSH)** hoy abre con una contraseña. Una contraseña se puede adivinar, robar o probar millones de veces. Una **llave** no.
- **Las ventanas (los puertos)**: cada programa que instalas puede abrir una. El cortafuegos es el portero que deja pasar solo lo que tú dices, y solo desde tu red.
- **El mantenimiento (los parches)**: cada semana se descubren fallas nuevas. El servidor se pone solo los parches de seguridad, sin esperar a que te acuerdes.

## 🧰 Lo que necesitas

- [ ] El [capítulo 1](01-laptop-vieja.md) listo: la laptop con Debian y conectada por cable.
- [ ] **Otra computadora** (la tuya) en la misma red, con una terminal: Linux, Mac o Windows (PowerShell ya trae `ssh`).
- [ ] 🛟 **Tu salida de emergencia:** el teclado y la pantalla de la propia laptop. Todo lo de este capítulo cambia **solo** lo que entra por la red; frente a la laptop, tu usuario y tu contraseña siguen funcionando. Si algo sale mal, levantas la tapa y lo deshaces ahí.

---

## Paso 1 · El chequeo (solo lectura)

```bash
cd homelab
sudo ./scripts/doors.sh
```

Este script **nunca cambia nada**, ni siquiera tiene `--apply`. Te dice cómo están las puertas hoy. En un Debian recién instalado vas a ver casi todo en 🔴 o 🟡: es normal, para eso es este capítulo. Córrelo otra vez al final: todo debería estar en ✅.

---

## Paso 2 · Tu llave

**En tu computadora** (no en el servidor), crea la llave si todavía no tienes una:

```bash
ssh-keygen -t ed25519 -C "mi-laptop"
```

Te pide una **frase** para proteger la llave: ponla. Así, si te roban la computadora, la llave sola no sirve.

Ahora copia la parte **pública** al servidor (cambia `usuario` y `IP-DEL-SERVIDOR`; la IP la ves en la laptop con `ip -br a`):

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub usuario@IP-DEL-SERVIDOR
```

> ⚠️ **La primera vez te pregunta "Are you sure you want to continue connecting?"** y te muestra una **huella** (`SHA256:…`). Antes de decir `yes`, compárala con la verdadera. Mírala **en la pantalla de la laptop**:
> ```bash
> ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
> ```
> Si coinciden, `yes`. Si no coinciden, **para**: alguien podría estar en el medio.

✅ **Comprobar:** `ssh usuario@IP-DEL-SERVIDOR` entra **sin pedirte la contraseña del servidor** (solo la frase de tu llave, si le pusiste una).
↩️ **Deshacer:** en el servidor, borra la línea de tu llave en `~/.ssh/authorized_keys`.

---

## Paso 3 · Prohibir las contraseñas

> 🔐 **La regla del candado:** *un candado solo sirve si estás seguro de que tu llave lo abre.* No sigas si el paso 2 no funcionó.

En el servidor, crea este archivo (cambia `usuario` por el tuyo):

```bash
sudo nano /etc/ssh/sshd_config.d/10-puertas.conf
```

```text
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
AllowUsers usuario
```

| Línea | Qué hace |
|---|---|
| `PasswordAuthentication no` | Nadie entra con contraseña por la red |
| `KbdInteractiveAuthentication no` | Cierra la "otra" forma de escribir una contraseña |
| `PermitRootLogin no` | `root` no puede entrar por la red, ni con llave |
| `AllowUsers usuario` | Solo tu usuario puede intentar entrar |

> 💡 **¿Por qué un archivo nuevo y no editar `sshd_config`?** Debian lee primero la carpeta `sshd_config.d/`, y en SSH **gana el primer valor que lee**. Tu archivo manda, el original queda intacto y para deshacerlo basta con borrar el tuyo.

Antes de aplicar, **revisa que no haya errores**:

```bash
sudo sshd -t                   # si no dice nada, está bien
sudo systemctl reload ssh      # aplica sin cortar tu sesión
```

✅ **Comprobar** desde tu computadora, **en una terminal nueva** (la vieja déjala abierta: es tu segunda salida de emergencia):

```bash
ssh usuario@IP-DEL-SERVIDOR                               # entra con la llave
ssh -o PubkeyAuthentication=no usuario@IP-DEL-SERVIDOR    # debe decir "Permission denied (publickey)"
```

Ese "Permission denied" es la buena noticia: **sin tu llave, nadie entra**.

↩️ **Deshacer** (desde la terminal vieja o frente a la laptop):
```bash
sudo rm /etc/ssh/sshd_config.d/10-puertas.conf && sudo systemctl reload ssh
```

---

## Paso 4 · El portero (cortafuegos)

```bash
sudo apt install --no-install-recommends ufw
sudo ufw default deny incoming      # por defecto, nadie entra
sudo ufw default allow outgoing     # el servidor sí puede salir (actualizaciones, etc.)
sudo ufw allow from 192.168.X.0/24 to any port 22 proto tcp    # SSH, solo desde tu red
sudo ufw enable
```

> ⚠️ **El orden importa.** Primero se permite SSH y **después** se activa. Al revés, el portero te cierra la puerta en la cara a ti mismo.

Cambia `192.168.X.0/24` por tu red: si la IP del servidor es `192.168.X.50`, tu red es `192.168.X.0/24` (la misma, terminada en `0/24`).

Más adelante, cada capítulo que instale algo agregará **su** regla (por ejemplo, el DNS en el capítulo 3), siempre limitada a tu red.

✅ **Comprobar:**
```bash
sudo ufw status verbose     # "Status: active", "deny (incoming)" y tu regla del 22
```
Y desde tu computadora, `ssh` sigue entrando.

↩️ **Deshacer:** `sudo ufw disable` (apaga el portero; las reglas quedan guardadas).

---

## Paso 5 · Parches de seguridad automáticos

```bash
sudo apt install --no-install-recommends unattended-upgrades apt-listchanges
sudo dpkg-reconfigure -plow unattended-upgrades     # responde "Sí"
sudo unattended-upgrade --dry-run                    # un simulacro: no instala nada
```

Por defecto en Debian, esto instala **los arreglos de Debian estable y los parches de seguridad** (nunca versiones nuevas de los programas) y **no reinicia** el servidor por su cuenta. Es lo que queremos: arreglos sin sorpresas.

✅ **Comprobar:** `cat /etc/apt/apt.conf.d/20auto-upgrades` muestra las dos líneas con `"1"`.
↩️ **Deshacer:** `sudo dpkg-reconfigure -plow unattended-upgrades` y responde "No".

---

## Paso 6 · Cable sí, Wi-Fi no

Si instalaste Debian por Wi-Fi, el instalador dejó la **contraseña de tu Wi-Fi escrita tal cual** en `/etc/network/interfaces`. Cualquiera que lea ese archivo la ve. El chequeo del paso 1 te avisa si está ahí (sin mostrarla).

Con el cable conectado, abre el archivo:

```bash
sudo cp -a /etc/network/interfaces /etc/network/interfaces.bak     # respaldo primero
sudo nano /etc/network/interfaces
```

- **Borra todas las líneas de la interfaz Wi-Fi** (la que empieza con `wl`, por ejemplo `wlo1`), incluidas `wpa-ssid` y `wpa-psk`.
- **Deja la del cable** (la que empieza con `en` o `eth`):

```text
allow-hotplug enp3s0
iface enp3s0 inet dhcp
```

```bash
sudo reboot
```

> 💡 Para que el servidor tenga siempre la misma IP, lo más simple es una **reserva DHCP en tu router**: le dices al router "a esta computadora, dale siempre esta IP".

✅ **Comprobar:** después del reinicio, `ip -br a` muestra el cable con IP y el Wi-Fi en `DOWN`. Y `sudo ./scripts/doors.sh` ya no avisa de la contraseña.
↩️ **Deshacer:** `sudo cp -a /etc/network/interfaces.bak /etc/network/interfaces && sudo reboot`

> 🔑 **Y cambia la contraseña de tu Wi-Fi** si el archivo estuvo en un disco que alguien más pudo leer (por ejemplo, si la laptop fue de otra persona o la vas a regalar).

---

## ✅ Al final de este capítulo

Corre el chequeo otra vez:

```bash
sudo ./scripts/doors.sh
```

- [ ] SSH: ✅ sin contraseñas, ✅ sin `root`, ✅ solo tu usuario.
- [ ] Cortafuegos: ✅ activo y ✅ entrada denegada por defecto.
- [ ] ✅ Parches de seguridad automáticos.
- [ ] ✅ Ninguna contraseña de Wi-Fi guardada.

Así salió en esta laptop el 9 de diciembre:

```text
doors.sh --check (read-only: nothing is changed)

SSH
  ✅ Passwords are not accepted (keys only).
  ✅ Keyboard-interactive login is off.
  ✅ root cannot log in over SSH.
  ✅ Only these users may log in: ekz
  • ekz has 1 authorized key(s).

Firewall
  ✅ ufw is active.
  ✅ Incoming: denied by default.

Listening ports
  • Listening on all interfaces (the firewall decides who gets in):
      tcp 22
      udp 21027
      tcp 22000
      udp 22000

Security updates
  ✅ Automatic security updates are on.

Wi-Fi
  ✅ No Wi-Fi password in /etc/network/interfaces.
```

> 💡 **¿Y esos puertos?** El `22` es SSH. El `22000` y el `21027` son de **Syncthing**, que copia archivos entre los equipos de la casa (llega en un capítulo próximo). Que un programa **escuche** no quiere decir que cualquiera entre: con `Incoming: denied by default`, el cortafuegos solo deja pasar lo que tú permitiste.

## 🧠 Lo que aprendí

- **Siempre deja una puerta de emergencia abierta** antes de cerrar otra: la terminal vieja, el teclado de la laptop.
- **Revisa antes de aplicar:** `sshd -t` tarda un segundo y te ahorra quedarte afuera.
- **Un "Permission denied" también es una prueba que pasa.** Comprobar que algo *no* funciona es tan importante como comprobar que sí.

**Siguiente →** Capítulo 3 · El DNS de la casa con bloqueo de publicidad *(próximamente)*.
