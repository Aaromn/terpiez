import 'package:flutter_background_service/flutter_background_service.dart';

import 'model.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'dart:async';
import 'dart:io';
import 'package:location/location.dart';

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';


double latitude = 0;
double logitude = 0;
bool checked = false;

// class MarkerBuilder extends StatefulWidget {
//   const MarkerBuilder({super.key});

//   @override
//   State<MarkerBuilder> createState() => _MarkerBuilder();
// }

// class _MarkerBuilder extends State<MarkerBuilder> {

//   @override
//   void initState(){
//     Future<List<dynamic>> _data = getLocation();
//   }

//   @override
//   Widget build(BuildContext context){

// }



class MyMarkers extends StatefulWidget {
  const MyMarkers({super.key});

  @override
  State<MyMarkers> createState() => _MyMarkers();
}

class _MyMarkers extends State<MyMarkers> {

  @override
  Widget build(BuildContext context) {
    return 
    ListenableBuilder(
      listenable: locationModel, 
      builder: (context, child) {
        return MarkerLayer(markers:
          [
           Marker(
              point: LatLng(locationModel.terpiez[locationModel.cur_terp]['lat'], locationModel.terpiez[locationModel.cur_terp]['lon']),
              width: 64,
              height: 64,
              child: Icon(Icons.flutter_dash, color: Colors.blue, size: 32,),
            ), 
          ]
         );
      });
  }
}


class MapBuild extends StatefulWidget {
  @override
  _MapBuild createState() => _MapBuild();
}

class _MapBuild extends State<MapBuild> {
  final Location _location = Location();
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      options: MapOptions(
        initialCenter: LatLng(38.9897, -76.936),
        initialZoom: 20,
      ),
      mapController: _mapController,
      children: [
        TileLayer( // Bring your own tiles
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', // For demonstration only
          userAgentPackageName: 'aaronespana812@gmail.com', // Add your app identifier
          // And many more recommended properties!
        ),
        RichAttributionWidget( // Include a stylish prebuilt attribution widget that meets all requirments
          attributions: [
            TextSourceAttribution(
              'OpenStreetMap contributors',
              onTap: () => launchUrl(Uri.parse('https://openstreetmap.org/copyright')), // (external)
            ),
            // Also add images...
          ],
        ),
        MyMarkers(),
        StreamBuilder<LocationData>(
          stream: _location.onLocationChanged,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();

            final latLng = LatLng(
              snapshot.data!.latitude!,
              snapshot.data!.longitude!,
            );

            WidgetsBinding.instance.addPostFrameCallback((_) {
              _mapController.move(latLng, 20);
            });

            

            return MarkerLayer(
              markers: [
                Marker(
                  point: latLng,
                  width: 40,
                  height: 40,
                  child: const Icon(
                    Icons.location_history,
                    color: Colors.blue,
                    size: 40,
                  ),
                ),
              ],
            );
          }
        )
      ],
    );
  }
}

// class ElevatedButtonExample extends StatefulWidget {
//   const ElevatedButtonExample({super.key});

//   @override
//   State<ElevatedButtonExample> createState() => _ElevatedButtonExampleState();
// }

// class _ElevatedButtonExampleState extends State<ElevatedButtonExample> {

//   @override
//   Widget build(BuildContext context) {

//     final ButtonStyle style = ElevatedButton.styleFrom(
//       textStyle: const TextStyle(fontSize: 16), 
//       backgroundColor: const Color.fromARGB(255, 255, 237, 237),
//       foregroundColor: Color.fromARGB(255, 83, 0, 0),
//     );

//     return 
//     ListenableBuilder(
//       listenable: locationModel, 
//       builder: (context, child) {
//         return ElevatedButton(
//           onPressed: locationModel.myBool ? () => locationModel.removeClosest(locationModel.cur_terp) : null,
//           style: style,
//           child: const Text('Catch it!'),);
//       });
    
//   }
// }

class ClosestTerpiez extends StatefulWidget {
  const ClosestTerpiez({super.key});

  @override
  State<ClosestTerpiez> createState() => _ClosestTerpiez();
}

class _ClosestTerpiez extends State<ClosestTerpiez> {
  var my_color = Colors.black;

  @override
  Widget build(BuildContext context) {
    return 
    ListenableBuilder(
      listenable: locationModel, 
      builder: (context, child) {
        if (locationModel.meter <= 10){my_color = Colors.green;}
        else {my_color = Colors.black;}
        return Text("${locationModel.meter}m", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: my_color));
      });
  }
}


class Finder extends StatefulWidget {
  const Finder({super.key});

  @override
  State<Finder> createState() => _FinderState();
}

class _FinderState extends State<Finder> {
  StreamSubscription<UserAccelerometerEvent>? _accelerometerSubscription;
  bool check = true;
  
  @override
  void initState() {
    super.initState();
    requestLocationPermission();
    _startInitialization();
    _initShake();
  }

  Future<void> _startInitialization() async {
    // 1. Wait for permission first!
    await requestLocationPermission();
    
    // 2. Only then load data and start updates
    if (!checked) {
      await _loadInitialData(); // Make sure this is awaited
      //FlutterBackgroundService().startService();
      locationModel.locationUpdate();
      checked = true;
    }
  }

  void _showDialog(String id) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        // Use OrientationBuilder to detect screen rotation
        return OrientationBuilder(
          builder: (context, orientation) {
            bool isLandscape = orientation == Orientation.landscape;

            return AlertDialog(
              content: isLandscape 
                ? Row( // Side-by-side for Landscape
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.file(File(terpzData.imageData[id]), width: 180, fit: BoxFit.contain),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(terpzData.terpData[id]['name'], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                            const Text("You caught a Terpiez!"),
                          ],
                        ),
                      )
                    ],
                  )
                : Column( // Vertical for Portrait
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.file(File(terpzData.imageData[id]), width: 256, fit: BoxFit.cover),
                      Text(terpzData.terpData[id]['name'], style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w500)),
                      const Align(alignment: Alignment.centerLeft, child: Text("You caught a Terpiez!")),
                    ],
                  ),
              actions: [
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    check = true;
                  },
                  child: const Text('Great!'),
                ),
              ],
            );
          }
        );
      },
    );
  }

  Future<void> _loadInitialData() async {
    locationModel.terpiez = await getLocation(); 
  }

  void _initShake() async {
    _accelerometerSubscription = userAccelerometerEventStream().listen(
      (UserAccelerometerEvent event) async {
        if ((event.x.abs() > 10 || event.y.abs() > 10 || event.z.abs() > 10) && check && locationModel.myBool && redis.connected) {
          soundModel.playSound();
          check = false;
          final targetTerp = locationModel.terpiez[locationModel.cur_terp];
          final String id = targetTerp['id'];
          await locationModel.removeClosest(locationModel.cur_terp);
          _showDialog(id);
        }
      },
    );
  }

  @override
  void dispose() {
    _accelerometerSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.0),
      child: 
        Column(
        children: [
          const Text('Terpiez Finder', style: TextStyle(fontSize: 40, height: 2)),
          Expanded( child: 
            OrientationBuilder(
              builder: (context, orientation) {
                return Flex(
                  direction: orientation == Orientation.portrait
                      ? Axis.vertical
                      : Axis.horizontal,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: MapBuild(),
                    ),
                    orientation == Orientation.landscape 
                      ? Expanded(
                          child: Column(
                            children: [
                              Text('Closest Terpiez', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),
                              ClosestTerpiez(),
                              // ElevatedButtonExample(),
                            ]
                          ),
                        )
                      : Column(
                          children: [ 
                            Text('Closest Terpiez', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)),

                            ClosestTerpiez(),
                            // ElevatedButtonExample(),
                            const SizedBox(height: 16),
                          ]
                        ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
