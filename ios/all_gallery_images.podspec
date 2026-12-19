#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint all_gallery_images.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'all_gallery_images'
  s.version          = '1.0.0'
  s.summary          = 'Lists the images in the device gallery on Android and iOS.'
  s.description      = <<-DESC
Lists the images in the device gallery, and loads thumbnails or original files on demand.
Also provides a photo picker that needs no permission.
                       DESC
  s.homepage         = 'https://github.com/raju-muliyashiya/all_gallery_images'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Raju Muliyashiya' => 'https://github.com/raju-muliyashiya' }
  s.source           = { :path => '.' }
  s.source_files = 'all_gallery_images/Sources/all_gallery_images/**/*'
  s.resource_bundles = {'all_gallery_images_privacy' => ['all_gallery_images/Sources/all_gallery_images/PrivacyInfo.xcprivacy']}
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
