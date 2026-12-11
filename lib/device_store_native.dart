import 'data.dart';

Future<DeviceStore> openDeviceStore() => SqliteStore.open();