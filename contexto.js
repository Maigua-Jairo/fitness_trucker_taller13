const fs = require('fs');
const path = require('path');

// Nombre del archivo final que contendrá todo el código
const OUTPUT_FILE = 'contexto_proyecto.md';
const ROOT_DIR = __dirname;

// Carpetas que ignoramos porque son pesadas, generadas o no contienen código fuente útil
const IGNORE_DIRS = [
    // Web / Node
    'node_modules', '.expo', '.vscode', '.opencode', '.git', 'assets', '__tests__', '.tamagui',
    // Flutter / Dart
    'build', '.dart_tool', '.idea', '.fvm',
    // Android / Gradle
    '.gradle', '.kotlin', '.cxx',
    // iOS / macOS
    'Pods', 'DerivedData', 'ephemeral'
];

// Archivos específicos que no queremos incluir
const IGNORE_FILES = [
    'package-lock.json', 'yarn.lock', 'pubspec.lock.bak',
    OUTPUT_FILE, 'export_context.js', 'contexto.js'
];

// Archivos incluidos por nombre exacto (no tienen extensión reconocida)
const ALLOWED_FILE_NAMES = ['pubspec.lock', 'analysis_options.yaml', 'local.properties'];

// Extensiones permitidas (web + Flutter + Android nativo)
const ALLOWED_EXTENSIONS = [
    // Web / JS
    '.js', '.jsx', '.ts', '.tsx', '.json', '.md',
    // Flutter / Dart
    '.dart', '.yaml', '.yml', '.arb',
    // Android nativo
    '.kt', '.kts', '.java', '.xml', '.gradle', '.properties', '.pro',
    // iOS / macOS
    '.swift', '.m', '.h', '.plist', '.xcconfig', '.pbxproj'
];

function buildContext(currentPath) {
    const items = fs.readdirSync(currentPath);

    for (const item of items) {
        const itemPath = path.join(currentPath, item);
        const stat = fs.statSync(itemPath);

        if (stat.isDirectory()) {
            if (!IGNORE_DIRS.includes(item)) {
                buildContext(itemPath);
            }
        } else {
            const ext = path.extname(item);
            const isAllowedExtension = ALLOWED_EXTENSIONS.includes(ext);
            const isAllowedName = ALLOWED_FILE_NAMES.includes(item);

            // Permitimos archivos de configuración que empiezan con punto (ej. .gitignore, eslint.config.js)
            const isConfigFile = item.startsWith('.') || item.includes('config');

            if (!IGNORE_FILES.includes(item) && (isAllowedExtension || isAllowedName || isConfigFile)) {
                try {
                    const content = fs.readFileSync(itemPath, 'utf8');
                    const relativePath = path.relative(ROOT_DIR, itemPath);

                    // Separador visual claro para que la IA distinga entre archivos
                    const separator = `\n\n================================================\n`;
                    const fileHeader = `\nARCHIVO: ${relativePath}\n================================================\n\n`;

                    fs.appendFileSync(path.join(ROOT_DIR, OUTPUT_FILE), separator + fileHeader + content);
                } catch (error) {
                    console.error(`Error leyendo ${itemPath}:`, error.message);
                }
            }
        }
    }
}

// 1. Inicializar/Limpiar el archivo de salida
fs.writeFileSync(path.join(ROOT_DIR, OUTPUT_FILE), '# Contexto Completo del Proyecto fitness_tracker\n');
console.log('Recopilando codigo...');

// 2. Ejecutar la lectura
buildContext(ROOT_DIR);

console.log(`Listo! Todo tu codigo se ha consolidado en el archivo: ${OUTPUT_FILE}`);