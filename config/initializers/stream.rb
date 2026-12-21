# Where the browser gets the sound from, on a server where Sonic Pi has no
# loudspeaker: the stream's WHEP address. STREAM_URL names it outright; with
# only STREAM_HOSTS set, the stream runs beside the app and the app hands the
# browser's offer on to it (StreamsController). Without either, Sonic Pi
# sounds on the machine itself and the page offers no sound. Always set, because an unset config.x answers with an
# empty options object instead of nil.
Rails.application.config.x.stream =
  ENV["STREAM_URL"].presence || (:same_host if ENV["STREAM_HOSTS"].present?)
