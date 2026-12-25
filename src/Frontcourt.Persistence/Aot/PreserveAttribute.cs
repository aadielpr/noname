using System;

namespace Frontcourt.Persistence
{
    [AttributeUsage(
        AttributeTargets.Class |
        AttributeTargets.Struct |
        AttributeTargets.Enum |
        AttributeTargets.Constructor |
        AttributeTargets.Method |
        AttributeTargets.Property |
        AttributeTargets.Field |
        AttributeTargets.Interface |
        AttributeTargets.Delegate,
        Inherited = false)]
    public sealed class PreserveAttribute : Attribute
    {
        public bool AllMembers { get; set; }
        public bool Conditional { get; set; }
    }
}
