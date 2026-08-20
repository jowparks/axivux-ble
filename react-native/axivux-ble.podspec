require "json"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))

Pod::Spec.new do |s|
  s.name         = "axivux-ble"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.license      = package["license"]
  s.author       = { "jowparks" => "jowparks@gmail.com" }
  s.homepage     = "https://github.com/jowparks/axivux-ble"
  s.platforms    = { :ios => "12.0" }
  s.source       = { :git => "https://github.com/jowparks/axivux-ble.git", :tag => "#{s.version}" }
  s.source_files = "ios/**/*.{h,m,mm,swift}"
  s.frameworks   = "CoreBluetooth"
  s.dependency "React-Core"
end
