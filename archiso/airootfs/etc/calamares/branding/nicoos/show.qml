/* === NicoOS 27 Extreme — presentazione dell'installer ===
 *
 * Sostituisce la presentazione predefinita di Calamares. Quella lasciava
 * trasparente lo sfondo delle slide, quindi alcune diapositive comparivano
 * con il colore estraneo del contenitore.
 *
 * Qui lo sfondo è un rettangolo nero opaco e colori di testo e titoli sono
 * impostati esplicitamente: titoli e testo nel rosso di NicoOS (#e3272b e la
 * sua variante più chiara #ff6b6b), gli stessi due colori primari del logo.
 *
 * Le stringhe sono tradotte in italiano, inglese, francese, spagnolo e
 * tedesco in base alla locale con cui gira l'installer (Qt.locale()), che
 * segue la lingua scelta all'avvio. Il testo italiano è il ripiego.
 */

import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    // Testo rosso su fondo nero, titoli nel rosso del logo.
    textColor: "#ff6b6b"
    titleColor: "#e3272b"
    fontFamily: "DejaVu Sans"

    readonly property var translations: ({
        it: {
            intro: "Benvenuto in NicoOS 27 Extreme",
            intro1: "Un desktop Arch Linux già pronto: Hyprland, SDDM e la shell dei sogni",
            intro2: "Preparati per la prima vera distro della NicoOfficial.",
            intro3: "usa Arch Linux senza andare attraverso l'inferno della configurazione.",
            shell: "Una shell, tutto a portata di mano",
            shell1: "Pannello con aree di lavoro e finestre, come una barra delle applicazioni.",
            shell2: "SUPER + R apre il launcher, SUPER + N il centro di controllo.",
            shell3: "Notifiche, calendario, appunti, sfondi e screenshot inclusi.",
            before: "Prima di iniziare",
            before1: "Servono un nome utente, la password dell'account e il fuso orario.",
            before2: "Controlla la tastiera e la lingua: le scegli in questa installazione.",
            before3: "La partizione scelta viene formattata: i dati presenti andranno persi.",
            progress: "Installazione in corso",
            progress1: "La copia del sistema richiede qualche minuto.",
            progress2: "Alla fine l'installer verifica initramfs, bootloader e desktop.",
            progress3: "Non spegnere il computer finché non compare il messaggio finale."
        },
        en: {
            intro: "Welcome to NicoOS 27 Extreme",
            intro1: "An Arch Linux desktop that is ready to use: Hyprland, SDDM and the dream shell",
            intro2: "Get ready for NicoOfficial's first real distribution.",
            intro3: "Use Arch Linux without going through configuration hell.",
            shell: "One shell, everything at hand",
            shell1: "A panel with workspaces and windows, like a taskbar.",
            shell2: "SUPER + R opens the launcher, SUPER + N the control center.",
            shell3: "Notifications, calendar, clipboard, wallpapers and screenshots included.",
            before: "Before you start",
            before1: "You need a user name, the account password and the time zone.",
            before2: "Check the keyboard and the language: you choose them during this installation.",
            before3: "The selected partition will be formatted: existing data will be lost.",
            progress: "Installation in progress",
            progress1: "Copying the system takes a few minutes.",
            progress2: "At the end the installer checks initramfs, bootloader and desktop.",
            progress3: "Do not power off the computer until the final message appears."
        },
        fr: {
            intro: "Bienvenue dans NicoOS 27 Extreme",
            intro1: "Un bureau Arch Linux prêt à l'emploi : Hyprland, SDDM et le shell de rêve",
            intro2: "Préparez-vous pour la première vraie distribution de NicoOfficial.",
            intro3: "Utilisez Arch Linux sans passer par l'enfer de la configuration.",
            shell: "Un seul shell, tout à portée de main",
            shell1: "Un panneau avec espaces de travail et fenêtres, comme une barre des tâches.",
            shell2: "SUPER + R ouvre le lanceur, SUPER + N le centre de contrôle.",
            shell3: "Notifications, calendrier, presse-papiers, fonds d'écran et captures inclus.",
            before: "Avant de commencer",
            before1: "Il faut un nom d'utilisateur, le mot de passe du compte et le fuseau horaire.",
            before2: "Vérifiez le clavier et la langue : vous les choisissez lors de cette installation.",
            before3: "La partition choisie sera formatée : les données existantes seront perdues.",
            progress: "Installation en cours",
            progress1: "La copie du système prend quelques minutes.",
            progress2: "À la fin, l'installateur vérifie initramfs, chargeur d'amorçage et bureau.",
            progress3: "N'éteignez pas l'ordinateur avant le message final."
        },
        es: {
            intro: "Bienvenido a NicoOS 27 Extreme",
            intro1: "Un escritorio Arch Linux listo para usar: Hyprland, SDDM y la shell de ensueño",
            intro2: "Prepárate para la primera distribución real de NicoOfficial.",
            intro3: "Usa Arch Linux sin pasar por el infierno de la configuración.",
            shell: "Una sola shell, todo a mano",
            shell1: "Un panel con áreas de trabajo y ventanas, como una barra de tareas.",
            shell2: "SUPER + R abre el lanzador, SUPER + N el centro de control.",
            shell3: "Notificaciones, calendario, portapapeles, fondos y capturas incluidos.",
            before: "Antes de empezar",
            before1: "Necesitas un nombre de usuario, la contraseña de la cuenta y la zona horaria.",
            before2: "Comprueba el teclado y el idioma: los eliges en esta instalación.",
            before3: "La partición elegida se formateará: los datos existentes se perderán.",
            progress: "Instalación en curso",
            progress1: "La copia del sistema tarda unos minutos.",
            progress2: "Al final el instalador comprueba initramfs, gestor de arranque y escritorio.",
            progress3: "No apagues el equipo hasta que aparezca el mensaje final."
        },
        de: {
            intro: "Willkommen bei NicoOS 27 Extreme",
            intro1: "Ein Arch-Linux-Desktop, der sofort einsatzbereit ist: Hyprland, SDDM und die Traum-Shell",
            intro2: "Mach dich bereit für die erste echte Distribution von NicoOfficial.",
            intro3: "Nutze Arch Linux, ohne durch die Konfigurationshölle zu gehen.",
            shell: "Eine Shell, alles zur Hand",
            shell1: "Ein Panel mit Arbeitsbereichen und Fenstern, wie eine Taskleiste.",
            shell2: "SUPER + R öffnet den Launcher, SUPER + N das Kontrollzentrum.",
            shell3: "Benachrichtigungen, Kalender, Zwischenablage, Hintergründe und Screenshots inklusive.",
            before: "Bevor du beginnst",
            before1: "Du brauchst einen Benutzernamen, das Kontopasswort und die Zeitzone.",
            before2: "Prüfe Tastatur und Sprache: du wählst sie bei dieser Installation.",
            before3: "Die gewählte Partition wird formatiert: vorhandene Daten gehen verloren.",
            progress: "Installation läuft",
            progress1: "Das Kopieren des Systems dauert einige Minuten.",
            progress2: "Am Ende prüft der Installer Initramfs, Bootloader und Desktop.",
            progress3: "Schalte den Computer erst aus, wenn die Abschlussmeldung erscheint."
        }
    })

    // Testo tradotto per la lingua dell'installer; l'italiano è il ripiego.
    function t(key) {
        var code = (Qt.locale().name || "").substring(0, 2).toLowerCase()
        var table = translations[code] || translations.it
        return table[key] || translations.it[key]
    }

    // Sfondo opaco: nessuna slide può più mostrare il colore del contenitore.
    Rectangle {
        anchors.fill: parent
        z: -2
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0;  color: "#000000" }
            GradientStop { position: 0.55; color: "#0a0a0a" }
            GradientStop { position: 1.0;  color: "#141414" }
        }
    }

    // Barretta d'accento in alto, nel rosso del logo.
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 3
        z: -1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "#e3272b" }
            GradientStop { position: 1.0; color: "#b41e22" }
        }
    }

    Image {
        source: "logo.png"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 16
        width: 92
        height: 92
        fillMode: Image.PreserveAspectFit
        opacity: 1.0
        z: -1
    }

    Timer {
        interval: 6000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    Slide {
        title: t("intro")
        content: [
            t("intro1"),
            t("intro2"),
            t("intro3")
        ]
    }

    Slide {
        title: t("shell")
        content: [
            t("shell1"),
            t("shell2"),
            t("shell3")
        ]
    }

    Slide {
        title: t("before")
        content: [
            t("before1"),
            t("before2"),
            t("before3")
        ]
    }

    Slide {
        title: t("progress")
        content: [
            t("progress1"),
            t("progress2"),
            t("progress3")
        ]
    }

    // Con la presentazione caricata in "V2" vengono chiamate anche queste.
    function onActivate() {
        presentation.currentSlide = 0;
    }

    function onLeave() {
    }
}
