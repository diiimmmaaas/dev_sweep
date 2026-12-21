import 'package:flutter/material.dart';

import 'app.dart';
import 'platform/macos/mac_storage.dart';

void main() => runApp(const Sweep(storage: MacStorage()));
