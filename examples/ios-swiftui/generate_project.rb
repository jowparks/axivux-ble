#!/usr/bin/env ruby
#
# Regenerates AxivuxDemo.xcodeproj.
#
# The project is checked in, so you only need this if you add a source file or want
# to change build settings. Run it with the ruby CocoaPods ships with:
#
#   ruby examples/ios-swiftui/generate_project.rb
#
require 'xcodeproj'
require 'fileutils'

ROOT         = File.expand_path(__dir__)
PROJECT_PATH = File.join(ROOT, 'AxivuxDemo.xcodeproj')
APP_SOURCES  = %w[AxivuxDemoApp.swift ToyController.swift ContentView.swift]
# The driver lives in the repo, not in the example. Referenced in place.
LIB_SOURCE   = '../../native/ios/ToyBroadcaster.swift'

FileUtils.rm_rf(PROJECT_PATH)
project = Xcodeproj::Project.new(PROJECT_PATH)

target = project.new_target(:application, 'AxivuxDemo', :ios, '16.0')

app_group = project.new_group('AxivuxDemo', 'AxivuxDemo')
APP_SOURCES.each { |f| target.add_file_references([app_group.new_file(f)]) }

lib_group = project.new_group('axivux-ble')
target.add_file_references([lib_group.new_file(LIB_SOURCE)])

settings = {
  'PRODUCT_BUNDLE_IDENTIFIER'   => 'com.example.axivuxdemo',
  'PRODUCT_NAME'                => '$(TARGET_NAME)',
  'INFOPLIST_KEY_CFBundleDisplayName' => 'AXIVUX Demo',
  'MARKETING_VERSION'           => '1.0',
  'CURRENT_PROJECT_VERSION'     => '1',
  'SWIFT_VERSION'               => '5.0',
  'TARGETED_DEVICE_FAMILY'      => '1,2',
  'CODE_SIGN_STYLE'             => 'Automatic',
  'DEVELOPMENT_TEAM'            => '', # set this in Xcode > Signing & Capabilities
  'GENERATE_INFOPLIST_FILE'     => 'YES',
  'INFOPLIST_KEY_UILaunchScreen_Generation'             => 'YES',
  'INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents' => 'YES',
  'INFOPLIST_KEY_UISupportedInterfaceOrientations'      => 'UIInterfaceOrientationPortrait',
  # Required, or iOS kills the app the moment CBPeripheralManager is created.
  'INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription' =>
    'Commands are sent to the toy as Bluetooth advertisements.',
  'ENABLE_USER_SCRIPT_SANDBOXING' => 'YES',
  'SWIFT_EMIT_LOC_STRINGS'        => 'NO',
}

target.build_configurations.each do |config|
  config.build_settings.merge!(settings)
end

project.save

# A shared scheme, so `xcodebuild -scheme AxivuxDemo` and Xcode's Run button both work.
scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(target)
scheme.set_launch_target(target)
scheme.save_as(PROJECT_PATH, 'AxivuxDemo', true)

puts "wrote #{PROJECT_PATH}"
