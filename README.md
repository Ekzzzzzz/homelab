<div align="center">

# 🏠 homelab · equipo viejo, seguridad a tope

**Una laptop de 2010 sin batería y una PC que estuvo 2 años parada, convertidas en un servidor seguro de verdad, sin comprar nada.**
Guía paso a paso: cada capítulo trae el porqué, los comandos, cómo comprobar que quedó bien y cómo deshacerlo.

🌐 **Español** · [English](README.en.md)

[![check](https://github.com/Ekzzzzzz/homelab/actions/workflows/check.yml/badge.svg)](https://github.com/Ekzzzzzz/homelab/actions/workflows/check.yml)
![Debian](https://img.shields.io/badge/Debian-13-A81D33?logo=debian&logoColor=white)
![Proxmox VE](https://img.shields.io/badge/Proxmox_VE-9-E57000?logo=proxmox&logoColor=white)
![Tailscale](https://img.shields.io/badge/Tailscale-ACL_por_etiquetas-242424?logo=tailscale&logoColor=white)
![Scripts: MIT](https://img.shields.io/badge/scripts-MIT-blue)
![Texto: CC BY 4.0](https://img.shields.io/badge/texto-CC_BY_4.0-lightgrey)

</div>

<!-- 📷 PENDIENTE: foto de los dos equipos (img/portada.jpg), sin nada personal al fondo -->

## 🤔 ¿Para quién es?

Para quien tiene **una laptop vieja en un cajón** o **una PC que ya no usa** y quiere un servidor en casa que sea **seguro de verdad**: sin puertos abiertos a internet, con respaldos cifrados y con avisos al celular cuando algo falla.

**Un equipo viejo no es un equipo gastado:** el disco de esta laptop tenía 16 años, pero apenas 350 días encendido. Aquí aprendes a medirlo y a darle un trabajo a su medida.

No hace falta saber mucho: yo empecé con bash básico. Cada capítulo explica el **porqué** con una analogía antes de cada comando.

## 🖥️ Los equipos

| | Laptop vieja | PC que estaba parada |
|---|---|---|
| **Equipo** | HP Compaq Presario CQ42 (2010) | PC de juegos sin usar desde hacía 2 años |
| **CPU / RAM** | Celeron T3500, 2 núcleos · 2 GB | Core i5-12400F, 6 núcleos · 16 GB |
| **Disco** | HDD de 320 GB con **980 000 ciclos** de cabezal | SSD NVMe de 1 TB |
| **Detalle** | **Sin batería** (estaba muerta), tapa cerrada | Sin monitor ni teclado: se maneja por la red |
| **Su trabajo** | DNS con bloqueo de publicidad, recibir respaldos, vigilar | Proxmox: máquinas virtuales aisladas |

## 🗺️ Cómo queda

```mermaid
flowchart LR
  subgraph Internet
    HOOK[Quien llama al webhook]
    HC[healthchecks.io]
    NTFY[Avisos al celular]
  end
  subgraph Tailnet[Red privada Tailscale · ACL por etiquetas]
    subgraph PVE[PC parada → Proxmox VE]
      PROD[VM producción<br/>n8n + PostgreSQL]
      LAB[VM laboratorio<br/>datos de prueba]
    end
    OLD[Laptop vieja<br/>Debian · DNS · respaldos]
    WS[Mi laptop<br/>Fedora]
  end
  HOOK -- "solo /webhook" --> PROD
  OLD -- "jala el respaldo cifrado · solo lectura" --> PROD
  OLD -- "copia" --> WS
  PROD & OLD & WS -- "latido cada 5 min" --> HC
  PVE & OLD -- "disco · respaldos · espacio" --> NTFY
```

## 📚 Los capítulos

| # | Capítulo | 🇪🇸 | 🇬🇧 |
|---|---|---|---|
| 1 | [La laptop vieja: ¿sirve todavía?](docs/es/01-laptop-vieja.md) — salud del disco, sin batería, tapa cerrada | ✅ | ✅ |
| 2 | [Cerrar las puertas: SSH solo con llave, cortafuegos y actualizaciones de seguridad](docs/es/02-cerrar-las-puertas.md) | ✅ | [✅](docs/en/02-closing-the-doors.md) |
| 3 | El DNS de la casa con bloqueo de publicidad (AdGuard Home) | 🔜 | 🔜 |
| 4 | Tailscale: tu red privada, sin abrir puertos | 🔜 | 🔜 |
| 5 | La PC parada → Proxmox endurecido (2FA, solo llaves, cortafuegos) | 🔜 | 🔜 |
| 6 | Máquinas virtuales aisladas, y la prueba de que no se ven | 🔜 | 🔜 |
| 7 | Docker sin puertos abiertos por la espalda | 🔜 | 🔜 |
| 8 | n8n + PostgreSQL, y exponer **solo** el webhook | 🔜 | 🔜 |
| 9 | Respaldos cifrados en 3 lugares, con la restauración probada | 🔜 | 🔜 |
| 10 | Avisos al celular y el "interruptor de hombre muerto" | 🔜 | 🔜 |
| 11 | La regla de las versiones: nada recién salido | 🔜 | 🔜 |

Cada capítulo tiene el mismo molde: **🤔 por qué** · **🧰 lo que necesitas** · los pasos · **✅ comprobar** · **↩️ deshacer** · **🧠 lo que aprendí**.

## 🛡️ Seguro de instalar

- **Nada de `curl | bash`.** Clonas el repo, lees el script y recién lo corres.
- **Los scripts solo leen por defecto.** Para cambiar algo hay que pedirlo con `--apply`: el script te muestra el archivo que va a escribir, te pregunta, guarda un `.bak` del anterior y te dice cómo deshacerlo.
- **Probados en cada cambio:** [ShellCheck](https://www.shellcheck.net/) y pruebas que nunca tocan el `/etc` real, en GitHub Actions (la insignia de arriba).
- **Sin datos personales:** antes de cada `push`, un escáner busca IPs, MACs, correos, teléfonos, tokens y llaves. Tiene que dar 0.

## 🚧 Lo que me falta

Es un homelab real, y esto todavía no está:

- [ ] **UPS con NUT**: sin batería, un apagón sigue apagando la laptop en seco.
- [ ] **Respaldos de las VMs enteras** (`vzdump`): hoy se respalda la aplicación, no la máquina.
- [ ] **Todo como código con Ansible**: hoy se configura a mano, siguiendo esta guía.

Cada pendiente que se cierre se vuelve un capítulo.

## 📄 Licencia

Úsalo, cópialo y cámbialo, también para tu trabajo. Solo te pido una cosa: **que digas de dónde salió**.

- **Los scripts:** licencia [MIT](LICENSE), la más usada en código abierto. Puedes usarlos donde quieras, siempre que dejes el aviso de autor. No vienen con garantía: léelos antes de correrlos.
- **El texto y las imágenes:** licencia [CC BY 4.0](docs/LICENSE). Puedes compartirlos y adaptarlos (por ejemplo, traducirlos o usarlos en una clase) citando la fuente.

---

<sub>Hecho por [@Ekzzzzzz](https://github.com/Ekzzzzzz). Mi bitácora completa es privada porque tiene direcciones reales; esto es la versión revisada y limpia.</sub>
