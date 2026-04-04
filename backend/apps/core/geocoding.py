"""Forward geocoding for job addresses (Nominatim — same source as the mobile app)."""

import json
import urllib.error
import urllib.parse
import urllib.request

from apps.core.geo import normalize_wgs84_pair

_USER_AGENT = 'FieldPulse/1.0 (backend; job start validation)'


def geocode_job_address_nominatim(address: str, timeout: float = 15.0):
    """
    Return (lat, lon) for the first Nominatim hit, or None.
    Uses the same policy as the Flutter navigation screen.
    """
    q = (address or '').strip()
    if not q:
        return None
    params = urllib.parse.urlencode({'q': q, 'format': 'json', 'limit': '1'})
    url = f'https://nominatim.openstreetmap.org/search?{params}'
    req = urllib.request.Request(url, headers={'User-Agent': _USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode()
        data = json.loads(raw)
        if not data:
            return None
        row = data[0]
        lat = float(row['lat'])
        lon = float(row['lon'])
        return normalize_wgs84_pair(lat, lon)
    except (urllib.error.URLError, TimeoutError, OSError, ValueError, KeyError, TypeError):
        return None
