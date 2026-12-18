class AddLyricsFocusToSongs < ActiveRecord::Migration[8.1]
  def change
    add_column :songs, :lyrics_focus, :boolean, default: false, null: false
  end
end
