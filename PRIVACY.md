# GodseonDongle 개인정보처리방침

시행일: 2026-11-30

GodseonDongle은 맥 내장 Wi-Fi는 그대로 두고 USB Wi-Fi 동글로 다른 Wi-Fi에 함께 붙거나, 안드로이드 폰의 USB 테더링을 맥의 인터넷으로 쓰게 해 주는 macOS 앱이에요. 사용자 계정이 없고, 개발자가 운영하는 서버도 없어요.

## 네트워크로 보내는 정보

- 사용 통계, 광고, 분석·추적 도구, 오류 보고 전송이 없어요. Wi-Fi 정보, 장치 정보, 사용 정보를 개발자나 다른 서버로 보내지 않아요.
- **업데이트 확인:** 앱을 켤 때 GitHub(`api.github.com`)에 이 저장소의 최신 릴리스 정보를 한 번 물어요(설정의 **지금 확인**을 누를 때도). 앱이 인터넷에 직접 보내는 요청은 이것 하나뿐이에요. IP 주소처럼 웹 요청에 늘 따라가는 정보는 GitHub이 받고, 앱 버전·장치·사용 정보는 넣지 않아요. 설정의 **켤 때 새 버전 확인**을 끄면 켤 때는 묻지 않아요. 새 버전의 **받기**와 **릴리스 노트**는 누를 때만 기본 브라우저로 GitHub 페이지를 열어요.
- **맥과 VM 사이:** 앱은 맥 안에서 작은 리눅스 VM을 띄우고, VM 안의 제어 API(`http://<VM 주소>:9408`)로 Wi-Fi 연결을 다뤄요. 루트 도우미의 USB/IP 서버(맥의 9408 포트)는 앱이 띄운 VM의 주소에서 오는 연결만 받아요. 이 통신은 맥과 그 VM 사이에서만 오가요.
- **동글과 폰 쪽 네트워크:** VM은 사용자가 고른 Wi-Fi와 폰 쪽 네트워크에 붙고 주소를 받고(DHCP) 연결을 확인하는 데 필요한 통신만 하고, 맥이 그쪽으로 보내는 통신을 넘겨 줘요. 그 통신의 내용을 따로 모으거나 다른 곳으로 보내지 않아요.

## 맥에 저장하는 정보

- **Wi-Fi 비밀번호:** 맥의 로그인 키체인에 "GodseonDongle: 네트워크 이름" 항목으로 저장해요. VM에는 맥에서 계산한 PSK만 넘겨요.
- **설정:** 저장한 네트워크(이름, 숨은 네트워크인지, IP 설정), 장치별 설정(장치 이름, USB ID, 폰의 일련번호), 국가 코드, 추가 경로, 언어, 업데이트 확인 여부와 건너뛴 버전은 앱 설정(`io.github.afy0817.GodseonDongle`)에 저장해요.
- **도우미 설정:** 쓸 장치와 맥 경로를 `~/Library/Application Support/GodseonDongle/helper.conf`에 적어 도우미에게 넘겨요.
- **로그:** VM 콘솔 로그는 `~/Library/Logs/GodseonDongle/console.log`, 도우미 로그는 `/var/log/godseon-dongled.log`에 쌓여요. VM 진단 정보는 **VM 진단 정보**를 누를 때만 `~/Library/Logs/GodseonDongle/diag.txt`로 저장해요.
- 이 정보는 사용자가 직접 보내지 않는 한 맥 밖으로 나가지 않아요. 앱을 지울 때 남는 것은 [README의 지우기](README.md#지우기)에 있어요.

## 바뀌는 경우

이 문서가 바뀌면 이 저장소의 `PRIVACY.md`를 고치고 시행일을 바꿔요.

## 문의

GitHub 저장소의 Issues로 문의해 주세요.

---

## Privacy Policy (English)

Effective: 2026-11-30

GodseonDongle is a macOS app that keeps the Mac's built-in Wi-Fi as it is and joins a second Wi-Fi network through a USB Wi-Fi dongle, or uses an Android phone's USB tethering as the Mac's internet. It has no user accounts, and the developer runs no server.

- No usage statistics, advertising, analytics, tracking or crash reporting. No Wi-Fi, device or usage information is sent to the developer or any other server.
- **Update check:** when the app starts it asks GitHub (`api.github.com`) once for this repository's latest release (also when you click Check Now in Settings). That is the only request the app itself makes to the internet. GitHub receives what every web request carries, such as your IP address; no app version, device or usage information is put in it. Turn off “Check for a new version at launch” in Settings and it doesn't ask at launch. A new version's Download and Release Notes open the GitHub page in your default browser only when you click them.
- **Between the Mac and the VM:** the app runs a small Linux VM on the Mac and manages the Wi-Fi connection through the VM's control API (`http://<VM address>:9408`). The root helper's USB/IP server (port 9408 on the Mac) accepts connections only from the address of the VM the app started. This traffic stays between the Mac and that VM.
- **The dongle's and the phone's networks:** the VM talks to the Wi-Fi network you choose and to the phone's network only to join it, get an address (DHCP) and check the connection, and passes on the traffic the Mac sends there. It does not collect that traffic or send it anywhere else.
- **Stored on the Mac only:** Wi-Fi passwords in the login keychain (“GodseonDongle: network name”; the VM gets only the PSK computed on the Mac). Saved networks (name, hidden or not, IP settings), per-device settings (device name, USB ID, a phone's serial number), country code, extra routes, language, whether to check for updates and a skipped version in the app's preferences (`io.github.afy0817.GodseonDongle`). The helper's settings in `~/Library/Application Support/GodseonDongle/helper.conf`. Logs in `~/Library/Logs/GodseonDongle/console.log` (VM console) and `/var/log/godseon-dongled.log` (helper); VM diagnostics are saved to `~/Library/Logs/GodseonDongle/diag.txt` only when you click VM Diagnostics. None of this leaves the Mac unless you send it yourself.
- **Changes:** when this policy changes, `PRIVACY.md` in this repository is updated along with its effective date.
- **Contact:** GitHub Issues of this repository.
