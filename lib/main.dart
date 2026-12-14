import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Configuración de Supabase
import 'core/config/supabase_config.dart';

// Taller: autenticación biométrica
import 'features/auth/data/datasources/biometric_datasource.dart';
import 'features/auth/domain/usecases/authenticate_user.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';

// Taller: contador de pasos y ruta GPS
import 'features/activity_monitor/data/sensors/accelerometer_source.dart';
import 'features/steps/presentation/cubit/step_counter_cubit.dart';
import 'features/steps/presentation/widgets/step_counter_widget.dart';
import 'features/tracking/presentation/widgets/route_map_widget.dart';

// Reto: detector de actividad con voz
import 'features/activity_monitor/data/voice/voice_announcer.dart';
import 'features/activity_monitor/presentation/cubit/activity_monitor_cubit.dart';
import 'features/activity_monitor/presentation/pages/activity_monitor_page.dart';

// Deber 10: historial en Supabase
import 'features/history/data/datasources/activity_remote_datasource.dart';
import 'features/history/presentation/cubit/history_cubit.dart';
import 'features/history/presentation/pages/history_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.publishableKey,
      );
    } on Exception catch (error, stackTrace) {
      debugPrint('No se pudo inicializar Supabase: ${error.runtimeType}');
      debugPrintStack(stackTrace: stackTrace);
    }
  } else {
    debugPrint(
      'Falta configurar SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY '
      '(o SUPABASE_ANON_KEY)',
    );
  }

  runApp(const FitnessApp());
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key});

  @override
  Widget build(BuildContext context) {
    final biometricDataSource = BiometricDataSourceImpl();
    final authenticateUser = AuthenticateUser(biometricDataSource);

    return MaterialApp(
      title: 'Fitness Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6366F1)),
        useMaterial3: true,
      ),
      home: BlocProvider(
        create: (_) => AuthBloc(authenticateUser),
        child: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isAuthenticated = false;

  void _onAuthSuccess() {
    setState(() {
      _isAuthenticated = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isAuthenticated) {
      return const HomePage();
    }
    return LoginPage(onAuthSuccess: _onAuthSuccess);
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness Tracker'),
        backgroundColor: const Color(0xFF6366F1),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // El cubit del contador vive mientras esté HomePage
            BlocProvider(
              create: (_) => StepCounterCubit(source: AccelerometerSource()),
              child: const StepCounterWidget(),
            ),
            const SizedBox(height: 16),
            const RouteMapWidget(),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _openActivityMonitor(context),
              icon: const Icon(Icons.record_voice_over),
              label: const Text('Detector de actividad (reto)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _openHistory(context),
              icon: const Icon(Icons.history),
              label: const Text('Historial de actividad'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF6366F1),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Abre el reto con su propio Cubit. Al cerrar la pantalla,
  /// el Cubit se cierra y detiene el sensor y la voz.
  void _openActivityMonitor(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) => ActivityMonitorCubit(
            source: AccelerometerSource(),
            voice: VoiceAnnouncer(),
          ),
          child: const ActivityMonitorPage(),
        ),
      ),
    );
  }

  /// Abre el historial y carga los registros al entrar.
  void _openHistory(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider(
          create: (_) => HistoryCubit(
            dataSource: ActivityRemoteDataSourceImpl(),
          )..load(),
          child: const HistoryPage(),
        ),
      ),
    );
  }
}
