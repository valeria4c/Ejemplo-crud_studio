import 'dart:io';

void main() async {
  print('===================================================');
  print('🚀 Agente Interactivo para Enviar a GitHub 🚀');
  print('===================================================\n');

  // 1. Preguntar por el link del nuevo repositorio
  stdout.write('🔗 1. Introduce el link del repositorio de GitHub: ');
  final repoLink = stdin.readLineSync()?.trim();

  if (repoLink == null || repoLink.isEmpty) {
    print('❌ Error: El link del repositorio es requerido.');
    return;
  }

  // 2. Preguntar por el commit de los cambios
  stdout.write('📝 2. Introduce el mensaje del commit: ');
  final commitMessage = stdin.readLineSync()?.trim();

  if (commitMessage == null || commitMessage.isEmpty) {
    print('❌ Error: El mensaje del commit es requerido.');
    return;
  }

  // 3. Establecer la rama main por default o pedir nombre
  stdout.write('🌿 3. Introduce el nombre de la rama (Presiona ENTER para usar "main"): ');
  String? branchName = stdin.readLineSync()?.trim();

  if (branchName == null || branchName.isEmpty) {
    branchName = 'main';
  }

  print('\n---------------------------------------------------');
  print('📋 Resumen de la operación:');
  print('   - Repositorio: $repoLink');
  print('   - Commit:      "$commitMessage"');
  print('   - Rama:        $branchName');
  print('---------------------------------------------------\n');

  stdout.write('¿Deseas continuar y subir los cambios? (s/n): ');
  final confirmation = stdin.readLineSync()?.trim().toLowerCase();

  if (confirmation != 's' && confirmation != 'si' && confirmation != 'sí') {
    print('🛑 Operación cancelada por el usuario.');
    return;
  }

  print('\n⏳ Ejecutando comandos de Git...\n');

  // Función para ejecutar comandos de Git y manejar la salida
  Future<ProcessResult> ejecutarComandoGit(List<String> args) async {
    print('👉 git ${args.join(' ')}');
    final result = await Process.run('git', args);
    
    if (result.stdout.toString().trim().isNotEmpty) {
      print('   ${result.stdout.toString().trim()}');
    }
    
    if (result.exitCode != 0) {
      // Ignorar el aviso de "nothing to commit"
      if (result.stdout.toString().contains('nothing to commit') || 
          result.stderr.toString().contains('nothing to commit')) {
        return result;
      }
      
      print('❌ Error ejecutando comando: git ${args.join(' ')}');
      if (result.stderr.toString().trim().isNotEmpty) {
        print('   Detalle: ${result.stderr.toString().trim()}');
      }
    }
    return result;
  }

  // Verificar si ya está inicializado git
  final checkGit = await Process.run('git', ['status']);
  if (checkGit.exitCode != 0) {
    if ((await ejecutarComandoGit(['init'])).exitCode != 0) return;
  }

  // Agregar los archivos
  if ((await ejecutarComandoGit(['add', '.'])).exitCode != 0) return;

  // Hacer el commit
  await ejecutarComandoGit(['commit', '-m', commitMessage]);

  // Cambiar el nombre de la rama principal
  if ((await ejecutarComandoGit(['branch', '-M', branchName])).exitCode != 0) return;

  // Configurar el remoto 'origin'
  final remoteCheck = await Process.run('git', ['remote', 'get-url', 'origin']);
  if (remoteCheck.exitCode == 0) {
    if ((await ejecutarComandoGit(['remote', 'set-url', 'origin', repoLink])).exitCode != 0) return;
  } else {
    if ((await ejecutarComandoGit(['remote', 'add', 'origin', repoLink])).exitCode != 0) return;
  }

  // Intentar hacer push
  print('\n🚀 Subiendo archivos a GitHub...');
  var pushResult = await ejecutarComandoGit(['push', '-u', 'origin', branchName]);

  // Manejar errores de permisos (403 / Permission denied)
  if (pushResult.exitCode != 0 && (pushResult.stderr.toString().contains('403') || 
      pushResult.stderr.toString().contains('denied'))) {
    
    print('\n⚠️  Parece que hay un problema de permisos (Error 403).');
    print('Esto sucede cuando tu cuenta de Git local no coincide con el dueño del repositorio.');
    print('¿Deseas intentar subir usando un Personal Access Token (PAT)? (s/n)');
    
    final useToken = stdin.readLineSync()?.trim().toLowerCase();
    
    if (useToken == 's' || useToken == 'si' || useToken == 'sí') {
      print('\n💡 Para generar un token: GitHub > Settings > Developer settings > Personal access tokens');
      stdout.write('🔑 Introduce tu Personal Access Token: ');
      final token = stdin.readLineSync()?.trim();
      
      if (token != null && token.isNotEmpty) {
        // Reconstruir el link con el token: https://token@github.com/usuario/repo.git
        final authenticatedLink = repoLink.replaceFirst('https://', 'https://$token@');
        
        print('🔄 Actualizando remoto con el Token...');
        await ejecutarComandoGit(['remote', 'set-url', 'origin', authenticatedLink]);
        
        print('\n🚀 Reintentando subida con Token...');
        pushResult = await ejecutarComandoGit(['push', '-u', 'origin', branchName]);
      }
    }
  }

  if (pushResult.exitCode == 0) {
    print('\n✅ ¡Proyecto subido a GitHub exitosamente! 🎉');
  } else {
    print('\n❌ No se pudo completar la subida. Revisa los errores arriba.');
  }
}
