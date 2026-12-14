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
import 'features/tracking/data/datasources/gps_datasource.dart';
import 'features/tracking/presentation/cubit/route_tracking_cubit.dart';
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

    const background = Color(0xFF0D0D0D);
    const surface = Color(0xFF1A1A1A);
    const lime = Color(0xFFBFF205);
    const orange = Color(0xFFF28705);
    const red = Color(0xFFF23005);

    return MaterialApp(
      title: 'Fitness Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: const ColorScheme.dark(
          primary: lime,
          onPrimary: background,
          secondary: orange,
          onSecondary: background,
          surface: surface,
          onSurface: Colors.white,
          error: red,
          onError: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: background,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
        ),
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;

  static const _titles = [
    'Hoy',
    'Detector con Voz',
    'Ruta GPS',
  ];

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF0D0D0D);
    const surface = Color(0xFF1A1A1A);
    const lime = Color(0xFFBFF205);

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => StepCounterCubit(source: AccelerometerSource()),
        ),
        BlocProvider(
          create: (_) => RouteTrackingCubit(dataSource: GpsDataSourceImpl()),
        ),
        BlocProvider(
          create: (_) => ActivityMonitorCubit(
            source: AccelerometerSource(),
            voice: VoiceAnnouncer(),
          ),
        ),
        BlocProvider(
          create: (_) => HistoryCubit(
            dataSource: ActivityRemoteDataSourceImpl(),
          ),
        ),
      ],
      child: Builder(
        builder: (context) {
          return Scaffold(
            backgroundColor: background,
            appBar: AppBar(
              title: Column(
                children: [
                  Text(
                    _titles[_currentIndex],
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    _formattedToday(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white54,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.history, color: lime),
                  tooltip: 'Historial de registros',
                  onPressed: () => _openHistory(context),
                ),
              ],
            ),
            body: IndexedStack(
              index: _currentIndex,
              children: const [
                StepCounterWidget(),
                ActivityMonitorPage(),
                SingleChildScrollView(
                  padding: EdgeInsets.all(16),
                  child: RouteMapWidget(),
                ),
              ],
            ),
            bottomNavigationBar: Container(
              decoration: const BoxDecoration(
                color: surface,
                border: Border(
                  top: BorderSide(color: Color(0xFF2A2A2A)),
                ),
              ),
              child: NavigationBar(
                backgroundColor: surface,
                indicatorColor: lime.withValues(alpha: 0.16),
                selectedIndex: _currentIndex,
                onDestinationSelected: (index) {
                  setState(() => _currentIndex = index);
                },
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.directions_walk_outlined,
                        color: Colors.white60),
                    selectedIcon: Icon(Icons.directions_walk, color: lime),
                    label: 'Pasos',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.record_voice_over_outlined,
                        color: Colors.white60),
                    selectedIcon: Icon(Icons.record_voice_over, color: lime),
                    label: 'Voz',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.map_outlined, color: Colors.white60),
                    selectedIcon: Icon(Icons.map, color: lime),
                    label: 'Mapa',
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _formattedToday() {
    final now = DateTime.now();
    const weekdays = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final dayName = weekdays[now.weekday - 1];
    return '$dayName ${now.day}/${now.month}';
  }

  void _openHistory(BuildContext context) {
    final historyCubit = context.read<HistoryCubit>()..load();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: historyCubit,
          child: const HistoryPage(),
        ),
      ),
    );
  }
}