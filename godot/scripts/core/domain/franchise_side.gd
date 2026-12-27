class_name FranchiseSide
extends RefCounted

enum Side {
	HOME,
	AWAY,
}


static func opposite(side: FranchiseSide.Side) -> FranchiseSide.Side:
	return FranchiseSide.Side.AWAY if side == FranchiseSide.Side.HOME else FranchiseSide.Side.HOME
