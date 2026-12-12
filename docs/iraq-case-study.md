# Origin: suspected Rockstar Games service restrictions in Iraq

**Investigator and project creator:** Mustafa Hasan ([@Mustafaiq1998x](https://github.com/Mustafaiq1998x))  
**Date:** 12 December 2026  
**Observed network:** Iraq, AS202651 (Noor Al-Bedaya)

The project originated from the author's investigation after reports of Rockstar Games Launcher connectivity problems following the reported GTA VI ban in Iraq. The author observed launcher error 6000.87 and tested ordinary network connectivity with PowerShell and OONI Probe.

## Recorded observations

The following are historical observations from the author's supplied measurement outputs, not live results from this toolkit.

| Target | Observed DNS / IPv4 | Observed connectivity |
| --- | --- | --- |
| www.rockstargames.com | 184.25.92.166 | TCP/TLS completed; HTTP 200 |
| socialclub.rockstargames.com | 104.255.105.71 | TCP 443 timeout |
| rgl-prod.ros.rockstargames.com | 192.81.241.101 | TCP 443 timeout |
| support.rockstargames.com | 184.25.92.166 | TCP/TLS completed; no HTTP response within timeout |
| gamedownloads.rockstargames.com | 184.29.225.151 | TCP/TLS completed; HTTP 404 at root path |

Both failed TCP destinations resolved to addresses identified in the supplied OONI reports as belonging to Take-Two Interactive (AS46555).

## Public measurement links

- [Social Club OONI measurement](https://explorer.ooni.org/m/20261212051350.427764_IQ_webconnectivity_5f34d7033e2fbee6), 05:13:17 UTC.
- [Launcher service OONI measurement](https://explorer.ooni.org/m/20261212055455.446479_IQ_webconnectivity_957a33d3d701f923), 05:54:23 UTC.

The supplied OONI outputs classify both as **Anomaly — TCP/IP blocking**. Both showed successful DNS resolution and failed TCP connection attempts. The links are the author's recorded measurement identifiers; the raw data has not been independently re-fetched for this source release.

Other measurements, including [RIPE Atlas 252150091](https://atlas.ripe.net/measurements/252150091/results) and [252151709](https://atlas.ripe.net/measurements/252151709/results), included successful TLS connections from Iraqi probes. These are counterevidence to a uniform block across every Iraqi network, even though probe connections do not necessarily represent home subscribers.

## Conclusion

The observations establish failed reachability from the measured connection and support investigation of selective TCP/IP filtering. They do **not** establish a nationwide block, the actor responsible, or the availability of console or multiplayer services. No VPN comparison results are included because such results were not supplied for this release. The project is intended to help others document reproducible diagnostics without assuming the cause in advance.
