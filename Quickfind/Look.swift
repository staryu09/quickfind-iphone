import UIKit

/// Colours and the result row, matched to the Android app.
enum Look {
    static let line = UIColor(red: 0x5A / 255.0, green: 0xA5 / 255.0, blue: 0xC2 / 255.0, alpha: 1)
    static let divider = UIColor(red: 0x2B / 255.0, green: 0x2B / 255.0, blue: 0x2B / 255.0, alpha: 1)
    static let tile = UIColor(red: 0x2F / 255.0, green: 0x5D / 255.0, blue: 0x70 / 255.0, alpha: 1)
    static let hint = UIColor(white: 0.5, alpha: 1)
    static let faint = UIColor(white: 0.62, alpha: 1)

    /// The magnifying glass from the app icon, for the title bar.
    @MainActor
    static func logo(_ side: CGFloat) -> UIImage {
        let size = CGSize(width: side, height: side)
        let k = side / 700
        return UIGraphicsImageRenderer(size: size).image { _ in
            line.setStroke()
            let ring = UIBezierPath(ovalIn: CGRect(x: 40 * k, y: 40 * k, width: 470 * k, height: 470 * k))
            ring.lineWidth = 60 * k
            ring.stroke()
            let handle = UIBezierPath()
            handle.move(to: CGPoint(x: 480 * k, y: 480 * k))
            handle.addLine(to: CGPoint(x: 640 * k, y: 640 * k))
            handle.lineWidth = 95 * k
            handle.lineCapStyle = .round
            handle.stroke()
            for (x, y) in [(170, 170), (285, 170), (170, 285), (285, 285)] as [(CGFloat, CGFloat)] {
                (x == 285 && y == 285 ? line : UIColor.white).setFill()
                UIBezierPath(roundedRect: CGRect(x: x * k, y: y * k, width: 95 * k, height: 95 * k),
                             cornerRadius: 24 * k).fill()
            }
        }
    }
}

final class ResultCell: UITableViewCell {
    static let reuse = "result"
    private let picture = UIImageView()
    private let title = UILabel()
    private let subtitle = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        let pressed = UIView()
        pressed.backgroundColor = Look.divider
        selectedBackgroundView = pressed

        picture.contentMode = .scaleAspectFit
        picture.layer.cornerRadius = 8
        picture.clipsToBounds = true
        picture.tintColor = Look.line
        title.font = UIFont.preferredFont(forTextStyle: .body)
        title.adjustsFontForContentSizeCategory = true
        title.textColor = UIColor(white: 0.93, alpha: 1)
        subtitle.font = UIFont.preferredFont(forTextStyle: .footnote)
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.textColor = Look.faint

        let words = UIStackView(arrangedSubviews: [title, subtitle])
        words.axis = .vertical
        words.spacing = 1
        let divider = UIView()
        divider.backgroundColor = Look.divider
        for view in [picture, words, divider] as [UIView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(view)
        }
        NSLayoutConstraint.activate([
            picture.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            picture.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            picture.widthAnchor.constraint(equalToConstant: 35),
            picture.heightAnchor.constraint(equalToConstant: 35),
            words.leadingAnchor.constraint(equalTo: picture.trailingAnchor, constant: 16),
            words.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            words.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            words.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 8),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 55),
            divider.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            divider.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            divider.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            divider.heightAnchor.constraint(equalToConstant: 1),
        ])
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show(_ item: Item) {
        title.text = item.title
        subtitle.text = item.subtitle
        subtitle.isHidden = item.subtitle.isEmpty
        switch item.kind {
        case .app:
            picture.image = Store.app(item.id).map { Icons.shared.icon(for: $0) }
        case .link: picture.image = UIImage(systemName: "link")
        case .contact: picture.image = UIImage(systemName: "person.crop.circle.fill")
        case .artist: picture.image = UIImage(systemName: "music.mic")
        case .album: picture.image = UIImage(systemName: "opticaldisc")
        }
    }
}

extension UIViewController {
    func tell(_ title: String, _ message: String? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default, handler: nil))
        present(alert, animated: true, completion: nil)
    }
}
