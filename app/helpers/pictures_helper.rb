module PicturesHelper
  # A character's pictures are files named after it in app/assets/images/characters: "<name>-icon.png" for the card
  # and "<name>-art.png" for its page, with the name as in a web address ("AI" is "ai"). One that has no such file is
  # shown without a picture.
  def character_picture(character, kind, **attributes)
    path = "characters/#{character.name.parameterize}-#{kind}.png"
    return unless Rails.application.assets.load_path.find(path)

    # The name is always written beside the picture, so the picture itself says nothing (alt is empty). Lazy: the
    # browser fetches it only when it is about to be seen, and never waits for it to show the page.
    image_tag path, alt: "", loading: "lazy", decoding: "async", **attributes
  end
end
