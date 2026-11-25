import QtQuick
import QtQuick.Window 2.15

Rectangle {
    id: root

    width: Screen.width
    height: Screen.height
    color: "#000000"

    property string accent: "#e3272b"
    property string accent2: "#b41e22"
    property string textColor: "#e3272b"
    property string textDim: "#b41e22"
    property string errorText: ""
    property bool loggingIn: false
    property string userName: "nicoos"

    // Traduzioni del greeter: la lingua segue la locale di sistema (LANG), come
    // la shell. L'italiano è il ripiego. Il greeter parte prima della sessione,
    // quindi resta su Qt.locale() e non usa NICOOS_LANG.
    readonly property var translations: ({
        it: {
            welcome: "Benvenuto.", login: "Accedi",
            username: "NOME UTENTE", password: "PASSWORD",
            loggingIn: "ACCESSO IN CORSO…", signIn: "ACCEDI",
            missingUser: "Inserisci un nome utente",
            loginFailed: "Autenticazione non riuscita — password errata?"
        },
        en: {
            welcome: "Welcome.", login: "Sign in",
            username: "USERNAME", password: "PASSWORD",
            loggingIn: "SIGNING IN…", signIn: "SIGN IN",
            missingUser: "Enter a user name",
            loginFailed: "Authentication failed — wrong password?"
        },
        fr: {
            welcome: "Bienvenue.", login: "Connexion",
            username: "NOM D'UTILISATEUR", password: "MOT DE PASSE",
            loggingIn: "CONNEXION…", signIn: "SE CONNECTER",
            missingUser: "Saisissez un nom d'utilisateur",
            loginFailed: "Échec de l'authentification — mot de passe incorrect ?"
        },
        es: {
            welcome: "Bienvenido.", login: "Iniciar sesión",
            username: "NOMBRE DE USUARIO", password: "CONTRASEÑA",
            loggingIn: "INICIANDO SESIÓN…", signIn: "INICIAR SESIÓN",
            missingUser: "Escribe un nombre de usuario",
            loginFailed: "Error de autenticación: ¿contraseña incorrecta?"
        },
        de: {
            welcome: "Willkommen.", login: "Anmelden",
            username: "BENUTZERNAME", password: "PASSWORT",
            loggingIn: "ANMELDUNG…", signIn: "ANMELDEN",
            missingUser: "Benutzernamen eingeben",
            loginFailed: "Anmeldung fehlgeschlagen — falsches Passwort?"
        }
    })

    readonly property string uiLanguage: {
        var code = (Qt.locale().name || "it").substring(0, 2).toLowerCase()
        return translations[code] ? code : "it"
    }

    function t(key) {
        return translations[uiLanguage][key]
    }

    // Sfondo
    Image {
        anchors.fill: parent
        source: config.background ? config.background : "background.png"
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: true
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.94
    }

    // Benvenuto
    Column {
        anchors.left: parent.left
        anchors.leftMargin: 80
        anchors.verticalCenter: parent.verticalCenter

        Text {
            text: root.t("welcome")
            color: root.textColor
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 42
            font.bold: true
        }
    }

    // Scheda di accesso
    Rectangle {
        id: card
        width: 400
        height: 336
        anchors.right: parent.right
        anchors.rightMargin: 140
        anchors.verticalCenter: parent.verticalCenter
        radius: 14
        color: "#0a0a0a"
        border.width: 1
        border.color: "#3a1215"
        opacity: 0.97

        Column {
            anchors.fill: parent
            anchors.margins: 32
            spacing: 14

            Text {
                text: root.t("login")
                color: root.textColor
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 24
                font.bold: true
            }

            Item { width: 1; height: 8 }

            Text {
                text: root.t("username")
                color: root.textDim
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.letterSpacing: 2
            }

            Rectangle {
                width: parent.width
                height: 42
                radius: 8
                color: "#121212"
                border.width: 1
                border.color: userField.activeFocus
                    ? root.accent : "#3a1215"

                TextInput {
                    id: userField
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.textColor
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 14
                    selectByMouse: true
                    text: root.userName

                    onAccepted: passwordField.forceActiveFocus()
                }
            }

            Text {
                text: root.t("password")
                color: root.textDim
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 10
                font.letterSpacing: 2
            }

            Rectangle {
                width: parent.width
                height: 42
                radius: 8
                color: "#121212"
                border.width: 1
                border.color: passwordField.activeFocus
                    ? root.accent : "#3a1215"

                TextInput {
                    id: passwordField
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.textColor
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 14
                    echoMode: TextInput.Password
                    passwordCharacter: "•"
                    selectByMouse: true

                    onAccepted: root.tryLogin()
                    onTextChanged: root.errorText = ""
                }
            }

            Text {
                text: root.errorText
                color: "#ff3b3b"
                visible: root.errorText !== ""
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 11
                elide: Text.ElideRight
                width: parent.width
            }

            Rectangle {
                width: parent.width
                height: 42
                radius: 8

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: root.accent
                    }
                    GradientStop {
                        position: 1.0
                        color: root.accent2
                    }
                }

                Text {
                    anchors.centerIn: parent
                    text: root.loggingIn
                        ? root.t("loggingIn") : root.t("signIn")
                    color: "#000000"
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 13
                    font.bold: true
                    font.letterSpacing: 2
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.tryLogin()
                }
            }
        }
    }

    // Orologio
    Text {
        id: clock
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 48
        color: root.textColor
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 40
        font.bold: true

        function tick() {
            var d = new Date()
            var hh = ("0" + d.getHours()).slice(-2)
            var mm = ("0" + d.getMinutes()).slice(-2)
            text = hh + ":" + mm
        }

        Component.onCompleted: tick()
    }

    Timer {
        interval: 10000
        running: true
        repeat: true
        onTriggered: clock.tick()
    }

    // Comportamento dell'accesso
    function tryLogin() {
        if (root.loggingIn)
            return

        if (userField.text.length === 0) {
            root.errorText = root.t("missingUser")
            return
        }

        root.loggingIn = true
        root.errorText = ""

        var idx = 0

        try {
            if (sessionModel.lastIndex !== undefined)
                idx = sessionModel.lastIndex
        } catch (e) {
            idx = 0
        }

        sddm.login(userField.text, passwordField.text, idx)
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.loggingIn = false
            root.errorText = root.t("loginFailed")
            passwordField.text = ""
            passwordField.forceActiveFocus()
        }

        function onLoginSucceeded() {
            root.loggingIn = true
        }
    }

    Component.onCompleted: {
        try {
            if (userModel.lastUser &&
                userModel.lastUser !== "") {
                root.userName = userModel.lastUser
            }
        } catch (e) {
            // Mantieni il nome utente predefinito
        }

        if (passwordField)
            passwordField.forceActiveFocus()
    }
}
