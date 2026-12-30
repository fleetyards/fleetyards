# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

module Rsi
  class StoreImageTest < ActiveSupport::TestCase
    URL = "https://media.robertsspaceindustries.com/abc/source.jpg"

    test ".allowed_url? takes pictures from RSI's image hosts" do
      assert StoreImage.allowed_url?(URL)
      assert StoreImage.allowed_url?("https://robertsspaceindustries.com/media/abc/source/Paint.png")
      assert StoreImage.allowed_url?("https://MEDIA.robertsspaceindustries.com/abc/source.JPG")
    end

    [
      nil,
      "",
      "not a url",
      "/etc/passwd.jpg",
      "file:///etc/passwd.jpg",
      "ftp://media.robertsspaceindustries.com/source.jpg",
      "http://media.robertsspaceindustries.com/source.jpg",
      "https://media.robertsspaceindustries.com:8080/source.jpg",
      "https://user:pass@media.robertsspaceindustries.com/source.jpg",
      "https://media.robertsspaceindustries.com@127.0.0.1/source.jpg",
      "https://media.robertsspaceindustries.com.example.com/source.jpg",
      "https://example.com/media.robertsspaceindustries.com/source.jpg",
      "https://169.254.169.254/latest/meta-data.jpg",
      "https://[::1]/source.jpg",
      "https://media.robertsspaceindustries.com/source.svg",
      "https://media.robertsspaceindustries.com/source.html",
      "https://media.robertsspaceindustries.com/source",
      "https://media.robertsspaceindustries.com"
    ].each do |url|
      test ".allowed_url? refuses #{url.inspect}" do
        refute StoreImage.allowed_url?(url)
      end
    end

    test ".attach stores the picture" do
      stub_request(:get, URL).to_return(status: 200, body: "image")
      paint = create(:model_paint)

      StoreImage.attach(paint, URL)

      assert_equal "source.jpg", paint.reload.store_image.filename.to_s
      assert_equal "image", paint.store_image.download
    end

    test ".attach does not follow a redirect off RSI's hosts" do
      stub_request(:get, URL).to_return(status: 302, headers: {"Location" => "https://internal.example/secret"})
      internal = stub_request(:get, "https://internal.example/secret").to_return(status: 200, body: "internal")
      paint = create(:model_paint)

      assert_raises(OpenURI::HTTPRedirect) { StoreImage.attach(paint, URL) }

      assert_not_requested internal
      refute paint.reload.store_image.attached?
    end
  end
end
