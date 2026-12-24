#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint flutter_libserialport.podspec' to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'flutter_libserialport'
  s.version          = '0.0.1'
  s.summary          = 'A new flutter plugin project.'
  s.description      = <<-DESC
A new flutter plugin project.
                       DESC
  s.homepage         = 'http://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Company' => 'email@example.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'FlutterMacOS'
  # libserialport is compiled from the copy in third_party, not downloaded.
  s.frameworks = 'IOKit', 'CoreFoundation'

  s.platform = :osx, '10.11'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'GCC_PREPROCESSOR_DEFINITIONS' => '$(inherited) LIBSERIALPORT_ATBUILD=1',
    'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_TARGET_SRCROOT}/libserialport" "${PODS_TARGET_SRCROOT}/../third_party/libserialport"'
  }
  s.swift_version = '5.0'
end
