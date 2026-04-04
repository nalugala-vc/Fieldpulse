"""Geodesic helpers (WGS84)."""

import math
from typing import Optional, Tuple


def normalize_wgs84_pair(
    latitude: Optional[float],
    longitude: Optional[float],
) -> Optional[Tuple[float, float]]:
    """
    Match Flutter [normalizeJobCoordinates]: swap axes when the latitude field
    clearly holds a longitude (|lat| > 90 and |lon| ≤ 90).
    """
    if latitude is None or longitude is None:
        return None
    lat = float(latitude)
    lon = float(longitude)
    if math.isnan(lat) or math.isnan(lon) or math.isinf(lat) or math.isinf(lon):
        return None
    if abs(lat) > 90 and abs(lon) <= 90 and abs(lat) <= 180:
        lat, lon = lon, lat
    if abs(lat) > 90 or abs(lon) > 180:
        return None
    return (lat, lon)


def haversine_distance_meters(
    lat1: float, lon1: float, lat2: float, lon2: float
) -> float:
    """Great-circle distance between two points in meters."""
    r = 6371000.0
    p1 = math.radians(lat1)
    p2 = math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlmb = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dlmb / 2) ** 2
    return 2 * r * math.asin(min(1.0, math.sqrt(a)))
