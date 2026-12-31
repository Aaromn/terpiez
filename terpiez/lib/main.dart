import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'stats.dart';
import 'model.dart';
import 'finder.dart';
import 'list.dart';

const MethodChannel _proximityServiceChannel = MethodChannel(
  'terpiez/proximity_service',
);

@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();

  if (service is AndroidServiceInstance) {
    service.setAsForegroundService();
    service.setForegroundNotificationInfo(
      title: "Terpiez Scanner",
      content: "Scanning for nearby Terpiez...",
    );
  }

  final Distance distance = const Distance();
  final FlutterLocalNotificationsPlugin notifications =
      FlutterLocalNotificationsPlugin();

  final prefs = await SharedPreferences.getInstance();
  String? locsRaw = prefs.getString('locations');
  List<dynamic> terpiez = locsRaw != null ? jsonDecode(locsRaw) : [];

  service.on('stopService').listen((event) {
    service.stopSelf();
  });

  service.on('updateLocation').listen((event) {
    final latitude = event?['latitude'] as num?;
    final longitude = event?['longitude'] as num?;

    if (latitude == null || longitude == null) {
      return;
    }

    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(
        title: "Terpiez Scanner",
        content: "Scanning for nearby Terpiez...",
      );
    }

    final userPos = LatLng(latitude.toDouble(), longitude.toDouble());

    for (var terp in terpiez) {
      double d = distance(LatLng(terp['lat'], terp['lon']), userPos);
      if (d <= 20) {
        notifications.show(
          id: 888,
          title: 'Terpiez Nearby!',
          body: 'A Terpiez is within 20 meters!',
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'proximity_channel',
              'Proximity Alerts',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
        );
      }
    }
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Create the notification channel explicitly
  final FlutterLocalNotificationsPlugin localNotifications =
      FlutterLocalNotificationsPlugin();

  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'proximity_channel',
    'Proximity Alerts',
    description: 'Notifications for nearby Terpiez',
    importance: Importance.high,
  );

  await localNotifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  await initializeService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: counterModel),
        ChangeNotifierProvider.value(value: terpzData),
        ChangeNotifierProvider(create: (context) => LocationModel()),
      ],
      child: const MyApp(),
    ),
  );
}

Future<void> initializeService() async {
  final service = FlutterBackgroundService();

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart, // Points to your function in model.dart
      autoStart: false,
      isForegroundMode: true,
      notificationChannelId: 'proximity_channel',
      initialNotificationTitle: 'Terpiez Scanner',
      initialNotificationContent: 'Looking for nearby Terpiez...',
      foregroundServiceNotificationId: 888,
      foregroundServiceTypes: [AndroidForegroundType.location],
    ),
    iosConfiguration: IosConfiguration(), // Leave empty if not using iOS
  );
}

Future<void> startProximityServices() async {
  await requestNotificationPermission();
  await requestLocationPermission();
  FlutterBackgroundService().startService();

  if (defaultTargetPlatform != TargetPlatform.android) {
    return;
  }

  final prefs = await SharedPreferences.getInstance();
  final locations = prefs.getString('locations') ?? '[]';

  try {
    await _proximityServiceChannel.invokeMethod('start', {
      'locations': locations,
    });
  } on MissingPluginException catch (e) {
    debugPrint('Native proximity service is unavailable: $e');
  } on PlatformException catch (e) {
    debugPrint('Failed to start native proximity service: $e');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Terpiez',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color.fromARGB(255, 226, 24, 25),
        ),
      ),
      home: const MyHomePage(),
    );
  }
}

class Preferences extends StatefulWidget {
  const Preferences({super.key});

  State<Preferences> createState() => _Preferences();
}

class _Preferences extends State<Preferences> {
  bool _isResetting = false;

  Future<void> _confirmResetUser() async {
    final shouldReset = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.white,
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: Colors.red,
            size: 48,
          ),
          title: Center(child: const Text("Clear User Data?")),
          content: const Text(
            "This is a destructive action, and will delete all of your progress. Do you really want to proceed?",
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color.fromARGB(255, 252, 229, 229)),
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text("No, cancel and keep my data", style: TextStyle(color: Color.fromARGB(255, 90, 15, 15))),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text("Yes, really clear"),
            ),
          ],
        );
      },
    );

    if (shouldReset != true) {
      return;
    }

    setState(() => _isResetting = true);

    try {
      final newUserId = await resetUserData();

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("User reset. New ID: $newUserId")));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Reset failed: $e")));
    } finally {
      if (mounted) {
        setState(() => _isResetting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Preferences"),
        backgroundColor: const Color.fromARGB(255, 226, 24, 25),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            Row(
              children: [
                const Text("Play Sounds: ", style: TextStyle(fontSize: 20)),
                const Spacer(),
                Switch(
                  value: soundModel.my_bool,
                  activeThumbColor: Colors.red,
                  onChanged: (bool value) async {
                    setState(() {
                      soundModel.my_bool = value;
                    });
                    await soundModel.set();
                    print(value);
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: _isResetting ? null : _confirmResetUser,
              child: _isResetting
                  ? const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white, 
                          ),
                        ),
                        SizedBox(width: 10),
                        Text("Resetting..."),
                      ],
                    )
                  : const Text("Reset User"),
            ),
          ],
        ),
      ),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePage();
}

class _MyHomePage extends State<MyHomePage> {
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  final security = SecurityService();
  late Future<bool> cred;
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  var checked = false;

  @override
  void initState() {
    super.initState();
    _setupNotificationInteraction();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (checked) {
        print("Already checked");
        // _checkfun();
      } else {
        _checkSecurity();
      }
    });
  }

  void _setupNotificationInteraction() {
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    // Add the "settings:" label here
    _notifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (details) {
        // Logic to switch to Finder Tab (Index 1)
        DefaultTabController.of(context).animateTo(1);
      },
    );
  }

  // Future<void> _checkfun() async {
  //   List<dynamic> prod = await getLocation();
  //   print(prod[0].toString());

  // }

  void showSnackbar(String s, color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(s),
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
      ),
    );
  }

  void _handleStateChange(bool currentResult) {
    if (redis.connected && !currentResult) {
      showSnackbar("Lost connection to the Redis Server", Colors.red);
    } else if (!redis.connected && currentResult) {
      showSnackbar("Connected to the Redis Server", Colors.blue);
    }
    redis.connected = currentResult;
  }

  Future<void> startConnectivityProbe() async {
    Timer.periodic(const Duration(seconds: 10), (timer) async {
      bool result;

      result = await redis.auth(redis.username, redis.password);

      print("The RESULT: " + result.toString() + "!!!");

      _handleStateChange(result);
    });
  }

  Future<void> _checkSecurity() async {
    bool exists = await security.hasCredentials();
    await terpzData.getTerpData();
    await counterModel.getData();
    await soundModel.get();
    print("This is where the bool is at!!! " + soundModel.my_bool.toString());
    if (!exists) {
      _showLoginDialog();
    } else {
      setState(() => checked = true);
      // We know that we have credintials so we can start downloading.
      Map<String, String?> credentials = await security.getCredentials();

      String? user = credentials['username'];
      String? pass = credentials['password'];

      if (user != null && pass != null) {
        redis.username = user;
        redis.password = pass;
        bool success = await redis.auth(user, pass);
        redis.connected = success;
        startConnectivityProbe();
        if (success) {
          await redis.downloadLoc();
          await startProximityServices();
          print("Redis auth was a success!!");
        } else {
          print("Redis auth was a failure!!");
        }
      } else {
        print("No credentials found!!!!!");
      }
    }
  }

  void _showLoginDialog() {
    showDialog(
      context: context,
      barrierDismissible: false, // Prevents closing by clicking outside
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Enter credentials for redis:'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _usernameController,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () async {
                bool success = await redis.auth(
                  _usernameController.text,
                  _passwordController.text,
                );

                if (!mounted) return;

                if (success) {
                  await security.saveCredentials(
                    _usernameController.text,
                    _passwordController.text,
                  );
                  await redis.downloadLoc();
                  await startProximityServices();

                  setState(() => checked = true);
                  redis.connected = success;
                  redis.username = _usernameController.text;
                  redis.password = _passwordController.text;

                  // Start saving the location data to memory

                  Navigator.pop(context);
                  startConnectivityProbe();
                  // We know that we can start downloading
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "Failed to connect to Redis. Check credentials.",
                      ),
                    ),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      initialIndex: 0,
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color.fromARGB(255, 226, 24, 25),
          foregroundColor: Colors.white,
          title: Text("Terpiez"),
          leading: Builder(
            builder: (context) {
              return IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () {
                  Scaffold.of(context).openDrawer();
                },
              );
            },
          ),
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: <Widget>[
              Tab(icon: Icon(Icons.query_stats), text: "Stats"),
              Tab(icon: Icon(Icons.search), text: "Finder"),
              Tab(icon: Icon(Icons.format_list_bulleted), text: "List"),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: <Widget>[
              Stats(), //
              Finder(), //
              MyListTab(),
            ],
          ),
        ),
        drawer: Drawer(
          // Add a ListView to the drawer. This ensures the user can scroll
          // through the options in the drawer if there isn't enough vertical
          // space to fit everything.
          child: ListView(
            // Important: Remove any padding from the ListView.
            padding: EdgeInsets.zero,
            children: [
              const DrawerHeader(
                child: Text('Options', style: TextStyle(fontSize: 32)),
              ),
              ListTile(
                title: const Text('Preferences'),
                leading: const Icon(Icons.settings),

                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const Preferences(),
                      settings: RouteSettings(arguments: null),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
