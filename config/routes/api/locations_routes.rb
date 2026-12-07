# By slug: it is made from the name, and the parent's name where another place
# shares it, so it reads as the place -- /locations/outpost-54-aberdeen.
resources :locations, only: %i[index show], param: :slug do
  collection do
    # Every jump point in the listed systems and the system it leads to: what
    # the systems page joins the systems with.
    get "jump-points", to: "locations#jump_points"
    # Who of the reader's friends and fleet mates has a place set, anywhere:
    # what the starmap marks on every system.
    get :people, to: "locations#people_anywhere"
  end

  member do
    # The system the place is in, as its bodies: what the strip at the top of
    # every location page draws.
    get :tree
    # Every place in that system the game positions on its starmap, in metres
    # from the star: what the starmap page draws.
    get :starmap
    # What sits directly inside, by kind, namesakes folded together.
    get :contents
    # The shops UEX lists at the place, with what each sells.
    get :shops
    # The rocks that spawn there, with the ores each holds.
    get :deposits
    # Who of the reader's friends and fleet mates is there, or inside it.
    get :people
  end
end
