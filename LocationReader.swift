import CoreLocation

class LocationReader: NSObject, CLLocationManagerDelegate , ObservableObject{
    private let manager = CLLocationManager()
    private var completion: ((String?) -> Void)?
    private var didRequestAuthorization = false
    private var retryCount = 0
    private let maxRetries = 4

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func readCountry(_ completion: @escaping (String?) -> Void) {
        self.completion = completion
        retryCount = 0

        guard CLLocationManager.locationServicesEnabled() else {
            print("LocationReader DEBUG: servicios de localización DESACTIVADOS")
            completion(nil)
            return
        }

        let status = manager.authorizationStatus
        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .notDetermined:
            didRequestAuthorization = true
            manager.requestWhenInUseAuthorization()
        default:
            print("LocationReader DEBUG: permiso denegado/restringido")
            completion(nil)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        handleAuth(manager.authorizationStatus)
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        handleAuth(status)
    }

    private func handleAuth(_ status: CLAuthorizationStatus) {
        if didRequestAuthorization {
            didRequestAuthorization = false
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                manager.requestLocation()
            } else {
                completion?(nil)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("LocationReader DEBUG: didFailWithError:", error.localizedDescription)
        // Reintentar alguna veces si procede
        if retryCount < maxRetries {
            retryCount += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                manager.requestLocation()
            }
            return
        }
        completion?(nil)
        completion = nil
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        print("LocationReader DEBUG: didUpdateLocations count = \(locations.count)")
        guard let loc = locations.last else {
            completion?(nil); completion = nil; return
        }

        print("LocationReader DEBUG: coord = \(loc.coordinate.latitude), \(loc.coordinate.longitude) accuracy=\(loc.horizontalAccuracy)")

        // Ignorar coordenadas (0,0) o con muy mala precisión
        if (loc.coordinate.latitude == 0 && loc.coordinate.longitude == 0)
            || loc.horizontalAccuracy < 0
            || loc.horizontalAccuracy > 5000 {
            if retryCount < maxRetries {
                retryCount += 1
                print("LocationReader DEBUG: coordenada inválida o imprecisa, reintentando (\(retryCount))")
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    manager.requestLocation()
                }
                return
            } else {
                completion?(nil); completion = nil; return
            }
        }

        // Pequeño delay antes de geocodear (evita kCLErrorDomain error 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            let geocoder = CLGeocoder()
            geocoder.reverseGeocodeLocation(loc) { [weak self] placemarks, error in
                DispatchQueue.main.async {
                    if let err = error {
                        print("LocationReader DEBUG: reverseGeocode error:", err.localizedDescription)
                    }
                    if let p = placemarks?.first {
                        let country = p.country ?? p.isoCountryCode
                        print("LocationReader DEBUG: reverseGeocode country = \(country ?? "nil")")
                        self?.completion?(country)
                        self?.completion = nil
                    } else {
                        print("LocationReader DEBUG: reverseGeocode returned nil placemark, reintentando...")
                        if let s = self, s.retryCount < s.maxRetries {
                            s.retryCount += 1
                            manager.requestLocation()
                        } else {
                            self?.completion?(nil)
                            self?.completion = nil
                        }
                    }
                }
            }
        }
    }
}
