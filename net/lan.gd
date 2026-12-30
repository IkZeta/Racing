extends RefCounted
# Direcciones de red local. La sala solo admite y solo busca equipos de estas redes.


static func plain(address: String) -> String:
	return address.trim_prefix("::ffff:").trim_prefix("0:0:0:0:0:ffff:").to_lower()


# Redes privadas, de enlace local y este mismo equipo. Nunca una dirección pública.
static func is_local(raw: String) -> bool:
	var address := plain(raw)
	if not address.is_valid_ip_address():
		return false
	if ":" in address:
		return address in ["::1", "0:0:0:0:0:0:0:1"] or address.substr(0, 4) in ["fe80", "fe90", "fea0", "feb0"] \
			or (address.length() > 4 and address.substr(0, 2) in ["fc", "fd"])
	var parts := address.split(".")
	var a := int(parts[0])
	var b := int(parts[1])
	return a in [10, 127] or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168) or (a == 169 and b == 254)


# Direcciones IPv4 de este equipo que puede usar otro de la misma red.
static func mine() -> PackedStringArray:
	var found := PackedStringArray()
	for address in IP.get_local_addresses():
		if "." in address and is_local(address) and not address.begins_with("127.") and not address.begins_with("169.254."):
			found.append(address)
	# Primero las redes domésticas habituales.
	found.sort()
	found.reverse()
	return found
