# VocaMac con acceso limitado

El directorio de trabajo es `~/Repos/vocamac-scoped`, rama `fix/scoped-dictation`. El clon de `~/Repos/vocamac` conserva main. La compilación ejecuta la interfaz original VocaMacApp con un identificador independiente para no sustituir la instalación oficial.

## Usar una sola tecla

1. Permite el micrófono de VocaMac Local. Para usar la tecla predeterminada F6 no necesitas Input Monitoring ni control global. Si tu teclado usa la fila superior para funciones multimedia, configura una tecla de función que llegue directamente a la app.
2. En VS Code o Microsoft Scout mantén F6 pulsada, espera al indicador de grabación, habla y suelta F6. Mantén el editor al frente hasta que termine la transcripción. Durante el dictado se añade Escape sin cambiar el registro de F6 para conservar el evento de liberación.
3. El resultado reemplaza el portapapeles. El pegado automático intenta usar la acción Pegar si ya está autorizada para el destino. Si el texto no aparece, comprueba primero el campo y después usa ⌘V. Si lo deseas, usa únicamente Choose Apps con Visual Studio Code y Microsoft Scout. No concedas control completo.
4. Para utilizar Option derecha en lugar de F6 elige Right Option y Holding it en los ajustes de dictado. Esta variante sí requiere Input Monitoring para la copia local. Si no quieres concederlo, mantén F6.

La autorización de Input Monitoring abarca el teclado a nivel del sistema. El código local solo instala la escucha pasiva de cambios de modificadores mientras está al frente una de las dos aplicaciones permitidas y se usa una tecla modificadora. Las teclas normales se registran mediante Carbon. Para configurar atajos el selector utiliza el monitor local de AppKit. El cambio de app cancela la sesión. Se conserva el flujo original de grabación, transcripción y gestión de modelos.

## Compilar

Cierra VocaMac Local antes de recompilar. Con Xcode instalado y Whisper Small en la caché de VocaMac, ejecuta lo siguiente.

```sh
cd ~/Repos/vocamac-scoped
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
VOCAMAC_SCOPED=1 ./scripts/build.sh release
open "dist/VocaMac Local.app"
```

La firma ad hoc puede requerir volver a autorizar micrófono o Input Monitoring tras recompilar. El modo local no usa el instalador automático de actualizaciones ni el esquema de URL de la copia oficial. La configuración local se guarda en local.vocamac.scoped. Ambas copias utilizan la carpeta de datos de VocaMac, incluidos los modelos y el historial. Utiliza una a la vez.

Los cambios principales están en Services/HotKeyManager.swift, Scoped/ScopedInput.swift, Views/HotKeySelectionControl.swift y Services/TextInjector.swift dentro de Sources/VocaMac. Las pruebas de destino están en Tests/VocaMacTests/ScopedPolicyTests.swift. La compilación ordinaria sin VOCAMAC_SCOPED mantiene el modo original.

## Comprobar el pegado de VS Code

Con la misma autorización limitada, prueba una frase corta en un editor nuevo, en el chat integrado y en el chat de Copilot en una ventana separada. Coloca el cursor en el destino antes de pulsar F6 y mantén esa ventana enfocada hasta que el texto aparezca una sola vez. No pulses Intro. El permiso cubre VS Code como aplicación y puede incluir varias ventanas.

El registro `Scoped delivery` indica la vía elegida. El menú nativo tiene prioridad. Si el menú deshabilita ⌘V y VS Code no expone el control enfocado, la app dirige ⌘V al proceso activo de VS Code. No envía teclas a toda la sesión. Si hay un campo de texto accesible y editable sin menú disponible, intenta reemplazar su selección. Tras intentar una acción no repite el pegado automáticamente. El resultado de la API por sí solo no confirma que el texto apareciera en pantalla.
