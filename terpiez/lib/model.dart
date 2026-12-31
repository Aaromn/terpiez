import 'package:flutter/foundation.dart'; // Required for ChangeNotifier
import 'package:flutter/material.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:latlong2/latlong.dart';
import 'package:location/location.dart';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart'
    hide PermissionStatus;
import 'package:redis/redis.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

final terpzData = TerpiezData();
final locationModel = LocationModel();
final redis = RedisService();
final counterModel = CounterModel();
final soundModel = Sounds();

const MethodChannel _proximityServiceChannel = MethodChannel(
  'terpiez/proximity_service',
);

Future<void> syncNativeProximityLocations() async {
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
    print("Native proximity service is unavailable: $e");
  } on PlatformException catch (e) {
    print("Could not sync proximity service locations: $e");
  }
}

class CounterModel with ChangeNotifier {
  int _count = 0;
  int _revision = 0;
  int get count => _count;
  int get revision => _revision;
  static const String _storageKey = 'countData';

  Future<void> increment() async {
    _count += 1;
    _revision += 1;
    await save();

    notifyListeners();
  }

  Future<void> reset() async {
    _count = 0;
    _revision += 1;
    await save();

    notifyListeners();
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_storageKey, _count.toString());
  }

  Future<void> getData() async {
    final prefs = await SharedPreferences.getInstance();
    String? countString = prefs.getString(_storageKey);

    if (countString != null) {
      // Update the class variable with the loaded data
      _count = int.parse(countString);
      print("Count loaded successfully!!!");
    } else {
      print("No data found in storage!!!");
    }

    notifyListeners();
  }
}

Future<String> createUser() async {
  final prefs = await SharedPreferences.getInstance();

  String? userId = prefs.getString('user_id');

  if (userId == null) {
    var uuid = const Uuid();
    String userId = uuid.v4();
    await prefs.setString('user_id', userId);
    return userId;
  } else {
    return userId;
  }
}

Future<List<dynamic>> getLocation() async {
  final prefs = await SharedPreferences.getInstance();

  String? locations = prefs.getString('locations');

  if (locations == null) {
    print("locations not downloaded");
    return [];
  } else {
    List<dynamic> decodedList = jsonDecode(locations);

    // 3. Cast it to a list of Maps
    return decodedList.map((item) => item as Map<String, dynamic>).toList();
    // var prod = jsonDecode(locations);
    // assert(prod is List);

    // return prod;
  }
}

class Sounds {
  bool my_bool = true;
  final player = AudioPlayer();

  Future<void> get() async {
    final prefs = await SharedPreferences.getInstance();

    String? sounds = prefs.getString('sounds');

    if (sounds == null) {
      await prefs.setString('sounds', "false");
      my_bool = false;
    } else {
      if (sounds == "true") {
        my_bool = true;
      } else if (sounds == "false") {
        my_bool = false;
      } else {
        print("ERROR IN SOUNDS!!!!!");
      }
    }
  }

  Future<void> set() async {
    final prefs = await SharedPreferences.getInstance();

    if (my_bool) {
      await prefs.setString('sounds', "true");
    } else {
      await prefs.setString('sounds', "false");
    }
  }

  void playSound() {
    if (my_bool) {
      player.play(AssetSource('star-twinkle-ding.mp3'));
    }
  }
}

Future<int> calculateDaysActive() async {
  final prefs = await SharedPreferences.getInstance();

  String? launchDateStr = prefs.getString('initial_launch_date');
  DateTime initialDate;

  if (launchDateStr == null) {
    print("There is nothing stored");
    initialDate = DateTime.now();
    await prefs.setString('initial_launch_date', initialDate.toIso8601String());
  } else {
    initialDate = DateTime.parse(launchDateStr);
  }

  DateTime today = DateTime.now();

  Duration difference = today.difference(initialDate);

  return difference.inDays;
}

// Future<(double, double)> get_location_helper() async {
//   Location location = Location();

//   LocationData locationData;
//   locationData = await location.getLocation();
//   return (locationData.latitude ?? 0, locationData.longitude ?? 0);

// }

Future<void> requestLocationPermission() async {
  var status = await Permission.locationWhenInUse.status;
  if (status.isDenied) {
    print("ayo");
    // We haven't asked for permission yet or the permission has been denied before, but not permanently.
  }

  // You can also directly ask permission about its status.
  if (await Permission.locationWhenInUse.isRestricted) {
    print("yee");
    // The OS restricts access, for example, because of parental controls.
  }
  print("ök");
  if (await Permission.locationWhenInUse.request().isGranted) {
    // Either the permission was already granted before or the user just granted it.
    print("kay");
  }

  var alwaysStatus = await Permission.locationAlways.status;
  if (alwaysStatus.isDenied || alwaysStatus.isRestricted) {
    alwaysStatus = await Permission.locationAlways.request();
  }

  if (!alwaysStatus.isGranted) {
    print("Background location permission was not granted.");
  }
}

Future<void> requestNotificationPermission() async {
  var status = await Permission.notification.status;
  if (status.isDenied) {
    print("ayo");
    // We haven't asked for permission yet or the permission has been denied before, but not permanently.
  }

  // You can also directly ask permission about its status.
  if (await Permission.notification.isRestricted) {
    print("yee");
    // The OS restricts access, for example, because of parental controls.
  }
  print("ök");
  if (await Permission.notification.request().isGranted) {
    // Either the permission was already granted before or the user just granted it.
    print("kay");
  }
}

class LocationModel with ChangeNotifier {
  bool myBool = false;
  List<dynamic> terpiez = [
    {'lat': 0.0, 'lon': 0.0},
  ];
  int cur_terp = 0;
  double meter = double.infinity;
  final Distance distance = const Distance();

  void locationUpdate() {
    final Location location = Location();
    location.onLocationChanged.listen((LocationData currentLocation) {
      final latitude = currentLocation.latitude;
      final longitude = currentLocation.longitude;

      if (latitude == null || longitude == null) {
        return;
      }

      FlutterBackgroundService().invoke('updateLocation', {
        'latitude': latitude,
        'longitude': longitude,
      });

      final latLng = LatLng(latitude, longitude);
      double my_min = double.infinity;
      double dist = 0;

      for (int i = 0; i < terpiez.length; i++) {
        dist = distance(LatLng(terpiez[i]['lat'], terpiez[i]['lon']), latLng);
        if (dist < my_min) {
          cur_terp = i;
          my_min = dist;
        }
      }

      meter = my_min;

      (meter <= 10) ? myBool = true : myBool = false;
      notifyListeners();
    });
  }

  Future<void> resetProgress() async {
    terpiez = await getLocation();
    cur_terp = 0;
    meter = double.infinity;
    myBool = false;
    notifyListeners();
  }

  Future<void> removeClosest(int terpIndex) async {
    final targetTerp = terpiez[terpIndex];
    final String id = targetTerp['id'];

    if (!terpzData.terpData.containsKey(id)) {
      // 1. Download Species Data
      String prod = await redis.downloadID(id);
      Map<String, dynamic> myDic = jsonDecode(prod) as Map<String, dynamic>;

      // 2. Get local directory for storage
      final directory = await getApplicationDocumentsDirectory();

      // 3. Download and Save FULL IMAGE
      String responseImage = await redis.downloadImage(myDic['image']);
      String rawImage = jsonDecode(responseImage);
      File imageFile = File('${directory.path}/image_$id.png');
      await imageFile.writeAsBytes(base64Decode(rawImage));
      terpzData.imageData[id] = imageFile.path;

      // 4. Download and Save THUMBNAIL
      String responseThumb = await redis.downloadImage(myDic['thumbnail']);
      String rawThumb = jsonDecode(responseThumb);
      File thumbFile = File('${directory.path}/thumb_$id.png');
      await thumbFile.writeAsBytes(base64Decode(rawThumb));
      terpzData.thumbData[id] = thumbFile.path;

      // 5. Update and Save JSON data
      terpzData.newTerp(id, myDic);
      terpzData.terpData[id]['count'] = 1;
      terpzData.terpData[id]['cordinates'] = [
        {'lat': targetTerp['lat'], 'lon': targetTerp['lon']},
      ];

      // 6. Update database
      await redis.setTerpz();
    } else {
      terpzData.terpData[id]['count'] += 1;
      terpzData.terpData[id]['cordinates'].add({
        'lat': targetTerp['lat'],
        'lon': targetTerp['lon'],
      });
      await terpzData.saveTerpData();
    }

    terpiez.removeAt(terpIndex);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locations', jsonEncode(terpiez));
    await syncNativeProximityLocations();
    await counterModel.increment();
  }
}

class TerpiezData with ChangeNotifier {
  static const String _storageKey = 'TerpData';
  static const String _imageStorageKey = 'ImageData';
  static const String _thumbStorageKey = 'ThumbData';

  Map<String, dynamic> terpData = {};
  Map<String, dynamic> imageData = {};
  Map<String, dynamic> thumbData = {};

  Future<void> getTerpData() async {
    final prefs = await SharedPreferences.getInstance();
    String? jsonString = prefs.getString(_storageKey);
    String? imageJsonString = prefs.getString(_imageStorageKey);
    String? thumbJsonString = prefs.getString(_thumbStorageKey);

    if (jsonString != null &&
        imageJsonString != null &&
        thumbJsonString != null) {
      // Update the class variable with the loaded data
      terpData = jsonDecode(jsonString) as Map<String, dynamic>;
      imageData = jsonDecode(imageJsonString) as Map<String, dynamic>;
      thumbData = jsonDecode(thumbJsonString) as Map<String, dynamic>;
      print(terpData);
      print("Data loaded successfully");
    } else {
      print("No data found in storage");
    }

    notifyListeners();
  }

  Future<void> saveTerpData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(_storageKey, jsonEncode(terpData));
    await prefs.setString(_imageStorageKey, jsonEncode(imageData));
    await prefs.setString(_thumbStorageKey, jsonEncode(thumbData));
  }

  Future<void> newTerp(String id, terp) async {
    terpData[id] = terp;
    await saveTerpData();
    //print(terpData);
    notifyListeners();
  }

  Future<void> clearCaughtData() async {
    final paths = <String>{
      ...imageData.values.whereType<String>(),
      ...thumbData.values.whereType<String>(),
    };

    for (final path in paths) {
      try {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      } catch (e) {
        print("Could not delete cached image $path: $e");
      }
    }

    terpData = {};
    imageData = {};
    thumbData = {};
    await saveTerpData();
    notifyListeners();
  }
}

Future<String> resetUserData() async {
  final prefs = await SharedPreferences.getInstance();

  await terpzData.clearCaughtData();
  await counterModel.reset();

  final resetDate = DateTime.now();
  await prefs.setString('initial_launch_date', resetDate.toIso8601String());
  await prefs.remove('user_id');
  final newUserId = await createUser();
  redis.uuid = newUserId;

  final credentials = await SecurityService().getCredentials();
  final username = credentials['username'];
  final password = credentials['password'];

  if (username != null && password != null) {
    redis.username = username;
    redis.password = password;
    final success = await redis.auth(username, password);
    redis.connected = success;

    if (success) {
      await redis.downloadLoc();
      await redis.setTerpz();
    }
  }

  await locationModel.resetProgress();
  await syncNativeProximityLocations();

  return newUserId;
}

class SecurityService {
  final _storage = FlutterSecureStorage(aOptions: AndroidOptions());

  // Store credentials
  Future<void> saveCredentials(String username, String password) async {
    await _storage.write(key: 'username', value: username);
    await _storage.write(key: 'password', value: password);
  }

  // Retrieve credentials
  Future<Map<String, String?>> getCredentials() async {
    String? user = await _storage.read(key: 'username');
    String? pass = await _storage.read(key: 'password');
    return {'username': user, 'password': pass};
  }

  // Delete credentials (Logout)
  Future<void> clearStorage() async {
    await _storage.deleteAll();
  }

  Future<bool> hasCredentials() async {
    bool hasUser = await _storage.containsKey(key: 'username');
    bool hasPass = await _storage.containsKey(key: 'password');

    return hasUser && hasPass;
  }
}

class RedisService {
  late Command command;
  String uuid = "";
  String username = "";
  String password = "";
  String addr = "cmsc436-0101-redis.cs.umd.edu";
  int port = 6380;
  bool connected = false;

  Future<void> initConnection() async {
    try {
      final RedisConnection conn = RedisConnection();
      command = await conn
          .connect(addr, port)
          .timeout(const Duration(seconds: 1));
    } catch (e) {
      connected = false;
      print("Connection Error in INITCONNECTION: $e");
    }
  }

  Future<bool> auth(String username, String password) async {
    try {
      if (!connected) {
        await initConnection();
      }

      var response = await command
          .send_object(['AUTH', username, password])
          .timeout(const Duration(seconds: 1));

      if (response == 'OK') {
        print("Connection and Auth Successful");
        return true;
      } else {
        print("Auth Failed: $response");
        return false;
      }
    } catch (e) {
      // This catches socket errors, timeouts, or incorrect host/port
      print("Connection Error: $e");
      return false;
    }
  }

  void showSnackbar(String s, context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> downloadLoc() async {
    try {
      // Use JSON.GET for ReJSON modules
      var response = await command
          .send_object(["JSON.GET", "locations", "."])
          .timeout(const Duration(seconds: 1));

      if (response == null) {
        print("No locations found on server.");
        //return [];
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('locations', response);
      print("Locations Downloaded!!!!!");

      //List<dynamic> decodedList = jsonDecode(response);

      //return decodedList.map((item) => item as Map<String, dynamic>).toList();
    } catch (e) {
      print("Download Error: $e");
      connected = false;
      //return [];
    }
  }

  Future<String> downloadID(String id) async {
    try {
      // 1. Await the response from Redis
      // Use JSON.GET for ReJSON modules
      var response = await command
          .send_object(["JSON.GET", "terpiez", id])
          .timeout(const Duration(seconds: 1));

      if (response == null) {
        print("No Terpiez ID found on server.");
      }

      return response;
    } catch (e) {
      connected = false;
      print("Download Error: $e");
      return "error";
    }
  }

  Future<String> downloadImage(String id) async {
    try {
      // 1. Await the response from Redis
      // Use JSON.GET for ReJSON modules
      var response = await command
          .send_object(["JSON.GET", "images", id])
          .timeout(const Duration(seconds: 1));

      if (response == null) {
        print("No Terpiez ID found on server.");
      }

      return response;
    } catch (e) {
      connected = false;
      print("Download Error: $e");
      return "error";
    }
  }

  Future<void> setTerpz() async {
    try {
      if (uuid == "") uuid = await createUser();
      if (username == "") return;

      Map<String, dynamic> prod = terpzData.terpData;

      try {
        await command
            .send_object(["JSON.SET", username, ".$uuid", jsonEncode(prod)])
            .timeout(const Duration(seconds: 1));
      } catch (e) {
        if (e.toString().contains("new objects must be created at the root")) {
          await command
              .send_object(["JSON.SET", username, ".", "{}"])
              .timeout(const Duration(seconds: 1));

          await command
              .send_object(["JSON.SET", username, ".$uuid", jsonEncode(prod)])
              .timeout(const Duration(seconds: 1));
        } else {
          rethrow;
        }
      }

      print("Cloud sync successful for user: $username");
    } catch (e) {
      connected = false;
      print("Set Error: $e!!!");
    }
  }
}
