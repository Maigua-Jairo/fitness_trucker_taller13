import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

// Taller: autenticación biométrica
import 'features/auth/data/datasources/biometric_datasource.dart';
import 'features/auth/domain/usecases/authenticate_user.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';

// Taller: contador de pasos y ruta GPS
import 'features/steps/presentation/widgets/step_counter_widget.dart';
import 'features/tracking/presentation/widgets/route_map_widget.dart';

// Reto: detector de actividad con voz
import 'features/activity_monitor/data/sensors/accelerometer_source.dart';
import 'features/activity_monitor/data/voice/voice_announcer.dart';
import 'features/activity_monitor/presentation/cubit/activity_monitor_cubit.dart';
import 'features/activity_monitor/presentation/pages/activity_monitor_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
            const StepCounterWidget(),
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
}
