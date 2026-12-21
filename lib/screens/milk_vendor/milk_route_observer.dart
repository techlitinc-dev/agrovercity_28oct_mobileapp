import 'package:flutter/material.dart';

/// Shared RouteObserver for milk pages so returning from another pushed page
/// (e.g. Clients → Bills) triggers `didPopNext` reload of clients/bills.
final RouteObserver<PageRoute<dynamic>> milkRouteObserver =
    RouteObserver<PageRoute<dynamic>>();
