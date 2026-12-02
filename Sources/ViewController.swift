import UIKit
import Darwin

final class DuyPhapEngine {
    static let shared = DuyPhapEngine()
    private var handle: UnsafeMutableRawPointer?

    func toggleSetPow(enabled: Bool) -> (Bool, String) {
        if !enabled {
            return (true, "setpow: OFF")
        }

        let path = (Bundle.main.bundlePath as NSString)
            .appendingPathComponent("Frameworks/duyphapios.dylib")

        guard FileManager.default.fileExists(atPath: path) else {
            return (false, "Không thấy Frameworks/duyphapios.dylib")
        }

        if handle == nil {
            dlerror()
            guard let ptr = dlopen(path, RTLD_NOW | RTLD_GLOBAL) else {
                let err = dlerror().map { String(cString: $0) } ?? "dlopen error"
                return (false, "Lỗi nạp dylib: \(err)")
            }
            handle = ptr
        }

        for symName in ["setpow", "setpow_on", "duyphapios_start", "init_dylib"] {
            if let sym = dlsym(handle, symName) {
                typealias Fn = @convention(c) () -> Void
                unsafeBitCast(sym, to: Fn.self)()
                break
            }
        }

        return (true, "setpow: ON • duyphapios.dylib ĐÃ CHẠY")
    }
}

final class PanelViewController: UIViewController {
    // Sửa thành địa chỉ IP/domain của máy chạy ~/keypanel_v4/app.py khi test từ iPhone
    private let serverBase = "http://127.0.0.1:5000"

    private let panel = UIView()
    private let borderGrad = CAGradientLayer()
    private let borderMask = CAShapeLayer()

    private let tabKey = UIButton(type: .system)
    private let tabMain = UIButton(type: .system)

    private let keyView = UIView()
    private let keyField = UITextField()
    private let btnConfirm = UIButton(type: .system)
    private let keyStatus = UILabel()

    private let mainView = UIView()
    private let timerValue = UILabel()
    private let powBox = UIView()
    private let powSwitch = UISwitch()
    private let dylibStatus = UILabel()

    private var verified = false
    private var leftSec = 0
    private var timer: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1)
        buildUI()
        showKeyTab()
        refreshPowLock()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let r = panel.bounds.insetBy(dx: -1.5, dy: -1.5)
        borderGrad.frame = r
        borderMask.path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: r.size), cornerRadius: 25.5).cgPath
        if borderGrad.superlayer == nil {
            panel.layer.addSublayer(borderGrad)
        }
    }

    private func buildUI() {
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.backgroundColor = UIColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 0.97)
        panel.layer.cornerRadius = 24
        panel.layer.shadowColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1).cgColor
        panel.layer.shadowRadius = 22
        panel.layer.shadowOpacity = 0.35
        panel.layer.shadowOffset = .zero
        view.addSubview(panel)

        borderGrad.colors = [
            UIColor(red: 0, green: 0.96, blue: 1, alpha: 0.95).cgColor,
            UIColor(red: 0.72, green: 0.30, blue: 1, alpha: 0.95).cgColor,
            UIColor(red: 1, green: 0.16, blue: 0.52, alpha: 0.95).cgColor
        ]
        borderGrad.startPoint = CGPoint(x: 0, y: 0)
        borderGrad.endPoint = CGPoint(x: 1, y: 1)
        borderGrad.cornerRadius = 25.5
        borderMask.lineWidth = 3
        borderMask.fillColor = UIColor.clear.cgColor
        borderMask.strokeColor = UIColor.black.cgColor
        borderGrad.mask = borderMask

        NSLayoutConstraint.activate([
            panel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18)
        ])

        let titleLbl = UILabel()
        titleLbl.translatesAutoresizingMaskIntoConstraints = false
        titleLbl.text = "PLUESKYV4LOYGGI"
        titleLbl.textColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        titleLbl.font = .systemFont(ofSize: 19, weight: .black)

        let adLbl = UILabel()
        adLbl.translatesAutoresizingMaskIntoConstraints = false
        adLbl.text = "ad:@ngottansang011"
        adLbl.textColor = UIColor(red: 0.85, green: 0.52, blue: 1, alpha: 1)
        adLbl.font = .systemFont(ofSize: 12, weight: .bold)

        tabKey.setTitle("key", for: .normal)
        tabKey.titleLabel?.font = .systemFont(ofSize: 14, weight: .black)
        tabKey.layer.cornerRadius = 12
        tabKey.addTarget(self, action: #selector(showKeyTab), for: .touchUpInside)

        tabMain.setTitle("main", for: .normal)
        tabMain.titleLabel?.font = .systemFont(ofSize: 14, weight: .black)
        tabMain.layer.cornerRadius = 12
        tabMain.addTarget(self, action: #selector(showMainTab), for: .touchUpInside)

        let tabBar = UIStackView(arrangedSubviews: [tabKey, tabMain])
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        tabBar.axis = .horizontal
        tabBar.distribution = .fillEqually
        tabBar.spacing = 10

        keyView.translatesAutoresizingMaskIntoConstraints = false
        mainView.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(titleLbl)
        panel.addSubview(adLbl)
        panel.addSubview(tabBar)
        panel.addSubview(keyView)
        panel.addSubview(mainView)

        keyField.translatesAutoresizingMaskIntoConstraints = false
        keyField.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.20, alpha: 1)
        keyField.textColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        keyField.font = .monospacedSystemFont(ofSize: 14, weight: .bold)
        keyField.layer.cornerRadius = 13
        keyField.autocapitalizationType = .none
        keyField.autocorrectionType = .no
        keyField.attributedPlaceholder = NSAttributedString(
            string: "Nhập key...",
            attributes: [.foregroundColor: UIColor.white.withAlphaComponent(0.38)]
        )
        keyField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 12, height: 44))
        keyField.leftViewMode = .always

        btnConfirm.translatesAutoresizingMaskIntoConstraints = false
        btnConfirm.setTitle("xác nhận", for: .normal)
        btnConfirm.setTitleColor(UIColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1), for: .normal)
        btnConfirm.backgroundColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        btnConfirm.titleLabel?.font = .systemFont(ofSize: 14, weight: .black)
        btnConfirm.layer.cornerRadius = 13
        btnConfirm.addTarget(self, action: #selector(verifyKey), for: .touchUpInside)

        keyStatus.translatesAutoresizingMaskIntoConstraints = false
        keyStatus.text = "Nhập key và bấm xác nhận."
        keyStatus.textColor = UIColor.white.withAlphaComponent(0.75)
        keyStatus.font = .systemFont(ofSize: 12, weight: .medium)
        keyStatus.textAlignment = .center
        keyStatus.numberOfLines = 2

        keyView.addSubview(keyField)
        keyView.addSubview(btnConfirm)
        keyView.addSubview(keyStatus)

        NSLayoutConstraint.activate([
            keyField.topAnchor.constraint(equalTo: keyView.topAnchor),
            keyField.leadingAnchor.constraint(equalTo: keyView.leadingAnchor),
            keyField.trailingAnchor.constraint(equalTo: keyView.trailingAnchor),
            keyField.heightAnchor.constraint(equalToConstant: 44),

            btnConfirm.topAnchor.constraint(equalTo: keyField.bottomAnchor, constant: 12),
            btnConfirm.leadingAnchor.constraint(equalTo: keyView.leadingAnchor),
            btnConfirm.trailingAnchor.constraint(equalTo: keyView.trailingAnchor),
            btnConfirm.heightAnchor.constraint(equalToConstant: 42),

            keyStatus.topAnchor.constraint(equalTo: btnConfirm.bottomAnchor, constant: 10),
            keyStatus.leadingAnchor.constraint(equalTo: keyView.leadingAnchor),
            keyStatus.trailingAnchor.constraint(equalTo: keyView.trailingAnchor),
            keyStatus.bottomAnchor.constraint(equalTo: keyView.bottomAnchor)
        ])

        let timerCard = UIView()
        timerCard.translatesAutoresizingMaskIntoConstraints = false
        timerCard.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.20, alpha: 1)
        timerCard.layer.cornerRadius = 15
        timerCard.layer.borderWidth = 1
        timerCard.layer.borderColor = UIColor(red: 0.72, green: 0.30, blue: 1, alpha: 0.5).cgColor

        let timerTitle = UILabel()
        timerTitle.translatesAutoresizingMaskIntoConstraints = false
        timerTitle.text = "THỜI GIAN KEY CÒN LẠI"
        timerTitle.textColor = UIColor(red: 0.85, green: 0.52, blue: 1, alpha: 1)
        timerTitle.font = .systemFont(ofSize: 11, weight: .bold)
        timerTitle.textAlignment = .center

        timerValue.translatesAutoresizingMaskIntoConstraints = false
        timerValue.text = "Chưa có key"
        timerValue.textColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        timerValue.font = .monospacedSystemFont(ofSize: 17, weight: .black)
        timerValue.textAlignment = .center

        timerCard.addSubview(timerTitle)
        timerCard.addSubview(timerValue)
        NSLayoutConstraint.activate([
            timerTitle.topAnchor.constraint(equalTo: timerCard.topAnchor, constant: 10),
            timerTitle.leadingAnchor.constraint(equalTo: timerCard.leadingAnchor, constant: 8),
            timerTitle.trailingAnchor.constraint(equalTo: timerCard.trailingAnchor, constant: -8),
            timerValue.topAnchor.constraint(equalTo: timerTitle.bottomAnchor, constant: 4),
            timerValue.leadingAnchor.constraint(equalTo: timerCard.leadingAnchor, constant: 8),
            timerValue.trailingAnchor.constraint(equalTo: timerCard.trailingAnchor, constant: -8),
            timerValue.bottomAnchor.constraint(equalTo: timerCard.bottomAnchor, constant: -10)
        ])

        powBox.translatesAutoresizingMaskIntoConstraints = false
        powBox.backgroundColor = UIColor(red: 0.08, green: 0.11, blue: 0.20, alpha: 1)
        powBox.layer.cornerRadius = 15
        powBox.layer.borderWidth = 1
        powBox.layer.borderColor = UIColor(red: 1, green: 0.16, blue: 0.52, alpha: 0.5).cgColor

        let powLbl = UILabel()
        powLbl.translatesAutoresizingMaskIntoConstraints = false
        powLbl.text = "setpow"
        powLbl.textColor = .white
        powLbl.font = .systemFont(ofSize: 15, weight: .black)

        powSwitch.translatesAutoresizingMaskIntoConstraints = false
        powSwitch.onTintColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        powSwitch.addTarget(self, action: #selector(onSetPow), for: .valueChanged)

        powBox.addSubview(powLbl)
        powBox.addSubview(powSwitch)
        NSLayoutConstraint.activate([
            powLbl.leadingAnchor.constraint(equalTo: powBox.leadingAnchor, constant: 14),
            powLbl.centerYAnchor.constraint(equalTo: powBox.centerYAnchor),
            powSwitch.trailingAnchor.constraint(equalTo: powBox.trailingAnchor, constant: -14),
            powSwitch.centerYAnchor.constraint(equalTo: powBox.centerYAnchor),
            powBox.heightAnchor.constraint(equalToConstant: 54)
        ])

        dylibStatus.translatesAutoresizingMaskIntoConstraints = false
        dylibStatus.text = "Frameworks/duyphapios.dylib sẵn sàng"
        dylibStatus.textColor = UIColor.white.withAlphaComponent(0.75)
        dylibStatus.font = .monospacedSystemFont(ofSize: 11, weight: .semibold)
        dylibStatus.textAlignment = .center
        dylibStatus.numberOfLines = 2

        mainView.addSubview(timerCard)
        mainView.addSubview(powBox)
        mainView.addSubview(dylibStatus)

        NSLayoutConstraint.activate([
            timerCard.topAnchor.constraint(equalTo: mainView.topAnchor),
            timerCard.leadingAnchor.constraint(equalTo: mainView.leadingAnchor),
            timerCard.trailingAnchor.constraint(equalTo: mainView.trailingAnchor),

            powBox.topAnchor.constraint(equalTo: timerCard.bottomAnchor, constant: 12),
            powBox.leadingAnchor.constraint(equalTo: mainView.leadingAnchor),
            powBox.trailingAnchor.constraint(equalTo: mainView.trailingAnchor),

            dylibStatus.topAnchor.constraint(equalTo: powBox.bottomAnchor, constant: 10),
            dylibStatus.leadingAnchor.constraint(equalTo: mainView.leadingAnchor),
            dylibStatus.trailingAnchor.constraint(equalTo: mainView.trailingAnchor),
            dylibStatus.bottomAnchor.constraint(equalTo: mainView.bottomAnchor),

            titleLbl.topAnchor.constraint(equalTo: panel.topAnchor, constant: 18),
            titleLbl.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 18),
            adLbl.centerYAnchor.constraint(equalTo: titleLbl.centerYAnchor),
            adLbl.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -18),

            tabBar.topAnchor.constraint(equalTo: titleLbl.bottomAnchor, constant: 12),
            tabBar.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 18),
            tabBar.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -18),
            tabBar.heightAnchor.constraint(equalToConstant: 38),

            keyView.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 14),
            keyView.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 18),
            keyView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -18),
            keyView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -18),

            mainView.topAnchor.constraint(equalTo: tabBar.bottomAnchor, constant: 14),
            mainView.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 18),
            mainView.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -18),
            mainView.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -18)
        ])
    }

    @objc private func showKeyTab() {
        keyView.isHidden = false
        mainView.isHidden = true
        tabKey.backgroundColor = UIColor(red: 0, green: 0.96, blue: 1, alpha: 1)
        tabKey.setTitleColor(UIColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1), for: .normal)
        tabMain.backgroundColor = UIColor(red: 0.09, green: 0.12, blue: 0.22, alpha: 1)
        tabMain.setTitleColor(.white, for: .normal)
    }

    @objc private func showMainTab() {
        keyView.isHidden = true
        mainView.isHidden = false
        tabMain.backgroundColor = UIColor(red: 0.72, green: 0.30, blue: 1, alpha: 1)
        tabMain.setTitleColor(.white, for: .normal)
        tabKey.backgroundColor = UIColor(red: 0.09, green: 0.12, blue: 0.22, alpha: 1)
        tabKey.setTitleColor(.white, for: .normal)
    }

    @objc private func verifyKey() {
        view.endEditing(true)
        let k = (keyField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !k.isEmpty, let url = URL(string: "\(serverBase)/api/verify") else {
            keyStatus.text = "Vui lòng nhập key!"
            return
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 8
        let dev = UIDevice.current.identifierForVendor?.uuidString ?? "ios"
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["key": k, "device_id": dev])

        URLSession.shared.dataTask(with: req) { [weak self] data, _, err in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let err = err {
                    self.keyStatus.text = "Lỗi kết nối: \(err.localizedDescription)"
                    return
                }
                guard let data = data,
                      let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    self.keyStatus.text = "Lỗi dữ liệu phản hồi"
                    return
                }
                let ok = (j["ok"] as? Bool) ?? false
                let rem = (j["remaining_seconds"] as? Int) ?? 0
                let msg = (j["message"] as? String) ?? "Lỗi"
                if ok && rem > 0 {
                    self.verified = true
                    self.leftSec = rem
                    self.keyStatus.text = "Hợp lệ! Đã mở tab main."
                    self.refreshPowLock()
                    self.startTimer()
                    self.showMainTab()
                } else {
                    self.verified = false
                    self.leftSec = 0
                    self.powSwitch.setOn(false, animated: true)
                    _ = DuyPhapEngine.shared.toggleSetPow(enabled: false)
                    self.keyStatus.text = msg
                    self.refreshPowLock()
                }
            }
        }.resume()
    }

    private func startTimer() {
        timer?.invalidate()
        renderTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.leftSec > 0 {
                self.leftSec -= 1
                self.renderTimer()
            } else {
                self.timer?.invalidate()
                self.verified = false
                self.powSwitch.setOn(false, animated: true)
                _ = DuyPhapEngine.shared.toggleSetPow(enabled: false)
                self.timerValue.text = "HẾT HẠN"
                self.refreshPowLock()
            }
        }
    }

    private func renderTimer() {
        let s = max(0, leftSec)
        let d = s / 86400
        let h = (s % 86400) / 3600
        let m = (s % 3600) / 60
        let sec = s % 60
        timerValue.text = d > 0
            ? String(format: "%dd %02dh %02dm %02ds", d, h, m, sec)
            : String(format: "%02dh %02dm %02ds", h, m, sec)
    }

    private func refreshPowLock() {
        powBox.isUserInteractionEnabled = verified
        powBox.alpha = verified ? 1.0 : 0.45
    }

    @objc private func onSetPow() {
        guard verified else {
            powSwitch.setOn(false, animated: true)
            dylibStatus.text = "Cần xác nhận key hợp lệ trước"
            return
        }
        let (_, txt) = DuyPhapEngine.shared.toggleSetPow(enabled: powSwitch.isOn)
        dylibStatus.text = txt
    }
}
