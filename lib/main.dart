import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Intentamos cargar .env; si falla, lo registramos pero la app sigue (getApiKey manejará ausencia)
  try {
    await dotenv.load(fileName: ".env");
    debugPrint("dotenv cargado correctamente.");
  } catch (e) {
    debugPrint("Error cargando .env: $e");
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WeatherAPI Demo',
      debugShowCheckedModeBanner: false,
      home: const WeatherScreen(),
    );
  }
}

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});
  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  final TextEditingController _ctrl = TextEditingController(text: 'London');
  bool loading = false;
  String? city;
  double? tempC;
  String? description;
  String? iconUrl;
  int? humidity;
  double? feelslike;

  /// Obtiene la API key de forma segura:
  /// 1) revisa --dart-define
  /// 2) intenta dotenv.env dentro de try/catch (si dotenv no fue inicializado no lanza excepción al usuario)
  String getApiKey() {
    const fromDefine = String.fromEnvironment('WEATHERAPI_KEY', defaultValue: '');
    if (fromDefine.isNotEmpty) return fromDefine;

    try {
      // Si dotenv no está inicializado, esto puede lanzar NotInitializedError; por eso va en try/catch.
      final fromDotenv = dotenv.env['WEATHERAPI_KEY'];
      if (fromDotenv != null && fromDotenv.isNotEmpty) return fromDotenv;
    } catch (e) {
      debugPrint('dotenv no inicializado o error leyendo .env: $e');
    }

    return '';
  }

  Future<void> fetchWeather(String q) async {
    setState(() {
      loading = true;
      // mantenemos resultados previos visibles hasta obtener nueva respuesta
    });

    final apiKey = getApiKey();
    if (apiKey.isEmpty) {
      setState(() {
        loading = false;
        city = null;
        tempC = null;
        description = 'ERROR: API key vacía. Usa .env o inicia con --dart-define=WEATHERAPI_KEY=TU_KEY';
        iconUrl = null;
        humidity = null;
        feelslike = null;
      });
      return;
    }

    final url = "http://api.weatherapi.com/v1/current.json?key=$apiKey&q=${Uri.encodeComponent(q)}&aqi=no";
    try {
      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body);
        setState(() {
          city = data['location']?['name'] ?? 'N/A';
          tempC = (data['current']?['temp_c'] is num) ? (data['current']!['temp_c'] as num).toDouble() : null;
          description = data['current']?['condition']?['text'] ?? 'N/A';
          final rawIcon = data['current']?['condition']?['icon'] ?? '';
          iconUrl = rawIcon.toString().startsWith('//') ? 'https:${rawIcon.toString()}' : rawIcon.toString();
          humidity = data['current']?['humidity'];
          feelslike = (data['current']?['feelslike_c'] is num) ? (data['current']!['feelslike_c'] as num).toDouble() : null;
          loading = false;
        });
      } else {
        // Mostrar el body de error para diagnosticar
        setState(() {
          loading = false;
          city = null;
          tempC = null;
          description = 'HTTP ${resp.statusCode}: ${resp.body}';
          iconUrl = null;
          humidity = null;
          feelslike = null;
        });
      }
    } catch (e) {
      setState(() {
        loading = false;
        city = null;
        tempC = null;
        description = 'Error al conectar: $e';
        iconUrl = null;
        humidity = null;
        feelslike = null;
      });
    }
  }

  Widget buildCard() {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (city == null && description == null) {
      return const Center(child: Text('Busca una ciudad y presiona "Buscar"'));
    }
    // Si description contiene mensaje de error, mostrar en rojo
    if (description != null && description!.startsWith('ERROR')) {
      return Center(child: Text(description!, style: const TextStyle(color: Colors.red)));
    }
    if (description != null && description!.startsWith('HTTP')) {
      return SingleChildScrollView(child: Text(description!, style: const TextStyle(color: Colors.red)));
    }

    return Column(
      children: [
        if (city != null) Text(city!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        if (iconUrl != null && iconUrl!.isNotEmpty) Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Image.network(iconUrl!, width: 64, height: 64, errorBuilder: (context, err, stack) => const SizedBox()),
        ),
        if (tempC != null) Text('${tempC!.toStringAsFixed(1)} °C', style: const TextStyle(fontSize: 32, color: Colors.blue)),
        if (feelslike != null) Text('Siente: ${feelslike!.toStringAsFixed(1)} °C'),
        if (description != null) Text(description!, style: const TextStyle(fontSize: 18)),
        if (humidity != null) Text('Humedad: $humidity%'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WeatherAPI Demo')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _ctrl, decoration: const InputDecoration(labelText: 'Ciudad o país')),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: loading ? null : () => fetchWeather(_ctrl.text.trim()),
                    child: loading ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Buscar'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: loading ? null : () => fetchWeather('London'), child: const Text('Ejemplo')),
              ],
            ),
            const SizedBox(height: 20),
            Expanded(child: SingleChildScrollView(child: buildCard())),
          ],
        ),
      ),
    );
  }
}
